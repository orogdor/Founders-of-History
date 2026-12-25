// Build an HD asset copy without altering the editable textures.
// NODE_PATH points to the pinned build-only sharp 0.34.5 installation.
// node tools/bake_hd_textures.cjs <source checkout> <copied project> [sample prefix]
// Then run Godot with tools/bake_hd_tree_resources.gd against the same copy.
"use strict";
const path = require("node:path");
const fs = require("node:fs/promises");
const crypto = require("node:crypto");
const sharp = require("sharp");

const [sourceArg, stageArg, samplePrefix] = process.argv.slice(2);
if (!sourceArg || !stageArg) throw Error("Provide the original checkout and its separate build copy.");
const source = path.resolve(sourceArg);
const stage = path.resolve(stageArg);
if (source.toLowerCase() === stage.toLowerCase()) throw Error("The bake requires a separate build copy.");

const slash = name => name.split(path.sep).join("/");
const abs = (root, name) => path.join(root, name);
const digest = value => crypto.createHash("sha256").update(value).digest("hex");
const png = {compressionLevel: 3};
const maxDimension = 16384;
const sceneImport = "res://scripts/hd_surface_import.gd";
sharp.cache({memory: 72, files: 0, items: 28});
sharp.concurrency(1);

async function walk(directory) {
    const rows = await fs.readdir(abs(source, directory), {withFileTypes: true});
    rows.sort((a, b) => a.name.localeCompare(b.name));
    const files = [];
    for (const row of rows) {
        const name = slash(path.join(directory, row.name));
        if (row.isDirectory()) files.push(...await walk(name));
        else if (row.isFile()) files.push(name);
    }
    return files;
}

const flat = name => /(^assets\/(ui|sapling-trees)\/|\/(portraits|preview|previews|icons|unit_cards|cards)\/|^assets\/house_designer\/.*(?:sheet|paper|icon|preview))/i.test(name);
const defaultRole = name => {
    if (flat(name)) return "flat";
    // These are brush coefficients and coverage, not a photographic albedo.
    // Sharpening their channels independently would move the garment's folds.
    if (name === "assets/painted/people/costume_brushwork.png" ||
        (/^assets\/painted\/people\/groom\//.test(name) && !name.endsWith("/iris.png"))) return "data";
    const stem = path.posix.parse(name).name.toLowerCase();
    if (/(^|[-_])(normal|normalmap|nrm|nrmgl)($|[-_])/.test(stem)) return "normal";
    if (/(^|[-_])(height|heightmap|depth|displacement|bump)($|[-_])/.test(stem)) return "height";
    if (/(^|[-_])(roughness|metallic|metalness|opacity|mask|ao|orm|emission|emissive|specular)($|[-_])/.test(stem)) return "data";
    return "color";
};
const packedHeight = name => /^assets\/painted\/campaign\/(forest|meadow|soil|stone)\.webp$/.test(name) || name === "assets/painted/nature/coastal_ground.webp" || /^assets\/painted\/variants\/((?:.+)_atlas|(?:meadow|reed|wood|stone|plaster|tile|forest|soil|earth|weave|sand|bark|foliage|water|brick|linen|hide|metal)_[0-7])\.png$/.test(name);
const artClass = name => {
    if (/wood|plank|stave|timber|bark|reed|shingle|ceiling/i.test(name)) return "wood";
    if (/cloth|linen|people|wool|silk|weave|felt|fabric/i.test(name)) return "fiber";
    if (/skin|water|glass|foliage|leaves|grass/i.test(name)) return "soft";
    return "mineral";
};

function relatedHeights(name) {
    const {dir, name: stem} = path.posix.parse(name);
    const shorter = stem.replace(/[-_](color|albedo|diffuse)$/i, "");
    return [stem, shorter].flatMap(base => ["_height.png", "-height.png", "_height.webp", "-height.webp", "_heightmap.png"].map(ext => path.posix.join(dir, base + ext)));
}

function configSet(text, section, field, value) {
    const marker = "[" + section + "]";
    let start = text.indexOf(marker);
    if (start < 0) {
        text = text.trimEnd() + "\n\n" + marker + "\n";
        start = text.indexOf(marker);
    }
    const after = start + marker.length;
    const end = text.indexOf("\n[", after);
    const body = text.slice(after, end < 0 ? text.length : end);
    const lines = body.split("\n");
    const i = lines.findIndex(line => line.startsWith(field + "="));
    const entry = field + "=" + value;
    if (i >= 0) lines[i] = entry;
    else lines.splice(1, 0, entry);
    return text.slice(0, after) + lines.join("\n") + (end < 0 ? "" : text.slice(end));
}

async function settings(name, section, values) {
    const destination = abs(stage, name);
    let text = await fs.readFile(destination, "utf8").catch(error => {
        if (error.code !== "ENOENT") throw error;
        return "";
    });
    text = text.replaceAll("\r\n", "\n");
    for (const [field, value] of Object.entries(values)) text = configSet(text, section, field, value);
    await fs.writeFile(destination, text);
}

async function ensureTextureImport(name) {
    if (!await fs.stat(abs(stage, name + ".import")).then(() => true, () => false)) {
        await fs.writeFile(abs(stage, name + ".import"), '[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\nsource_file="res://' + name + '"\n');
    }
}

async function textureSettings(name, role) {
    if (role === "flat") return;
    await ensureTextureImport(name);
    await settings(name + ".import", "params", {
        "compress/mode": 2,
        "compress/high_quality": false,
        "compress/normal_map": role === "normal" ? 1 : 0,
        "compress/channel_pack": role === "height" ? 1 : 0,
        "mipmaps/generate": true,
        "mipmaps/limit": -1,
        "detect_3d/compress_to": 0,
        ...(packedHeight(name) ? {"process/fix_alpha_border": false} : {}),
    });
}

const loose = new Set();
const roles = new Map();
const needsNormal = new Set();
const embedded = new Map();
const modelTasks = [];
const stats = {loose: 0, embedded: 0, embeddedReferences: 0, vectors: 0, processed: 0, heightFiles: 0, authoredHeightLinks: 0, normals: 0, compressed: 0, failures: [], capped: []};

function gltfImageIndex(textures, texture) {
    if (texture?.index == null) return undefined;
    const slot = textures[texture.index] ?? {};
    return slot.extensions?.EXT_texture_webp?.source ?? slot.source;
}

function gltfRole(model) {
    const hints = new Map();
    const missingNormal = new Set();
    const textures = model.textures ?? [];
    const assign = (texture, role) => {
        const i = gltfImageIndex(textures, texture);
        if (i != null && (!hints.has(i) || role === "color")) hints.set(i, role);
        return i;
    };
    for (const m of model.materials ?? []) {
        const pbr = m.pbrMetallicRoughness ?? {};
        assign(m.normalTexture, "normal");
        assign(m.occlusionTexture, "data");
        assign(m.emissiveTexture, "data");
        assign(pbr.metallicRoughnessTexture, "data");
        const i = assign(pbr.baseColorTexture, "color");
        if (i != null && !m.normalTexture && !m.extensions?.KHR_materials_unlit) missingNormal.add(i);
    }
    return {hints, missingNormal};
}

function parseModel(buffer) {
    if (buffer.readUInt32LE(0) !== 0x46546c67 || buffer.readUInt32LE(4) !== 2) throw Error("Unsupported GLB header");
    const len = buffer.readUInt32LE(12);
    return {json: JSON.parse(buffer.toString("utf8", 20, 20 + len)), binary: buffer.subarray(20 + len)};
}

function imageBytes(image, model, binary) {
    if (image.uri?.startsWith("data:")) return Buffer.from(image.uri.split(",", 2)[1], "base64");
    const view = model.bufferViews?.[image.bufferView];
    if (!view || view.buffer !== 0 || binary.readUInt32LE(4) !== 0x004e4942) throw Error("Missing GLB image buffer");
    const at = 8 + (view.byteOffset ?? 0);
    return binary.subarray(at, at + view.byteLength);
}

async function indexModel(name) {
    const {json, binary} = parseModel(await fs.readFile(abs(source, name)));
    if (!json.images?.length) return;
    const {hints, missingNormal} = gltfRole(json);
    const dir = path.posix.dirname(name);
    let changed = false;
    for (const [i, image] of json.images.entries()) {
        const role = hints.get(i) ?? "data";
        let target;
        if (image.uri && !image.uri.startsWith("data:")) {
            target = path.posix.normalize(path.posix.join(dir, decodeURIComponent(image.uri)));
            if (!loose.has(target)) continue;
        } else {
            const bytes = imageBytes(image, json, binary);
            const id = digest(bytes);
            // Keep the stock finish ID at the end of the name because the
            // building material lookup uses it to select its painted variant.
            const stockId = image.name?.match(/^([a-f0-9]{8}(?:-[a-f0-9]+){4})(?::crop)?$/i);
            const suffix = stockId ? "_" + stockId[1] + (image.name.endsWith(":crop") ? "_crop" : "") : "";
            const key = id + suffix;
            target = "assets/hd_embedded/" + id.slice(0, 20) + suffix + ".png";
            if (!embedded.has(key)) embedded.set(key, {target, bytes});
            image.uri = path.posix.relative(dir, target).split("/").map(encodeURIComponent).join("/");
            delete image.bufferView;
            delete image.mimeType;
            changed = true;
            stats.embeddedReferences++;
        }
        if (!roles.has(target) || role === "color") roles.set(target, role);
        if (missingNormal.has(i)) needsNormal.add(target);
    }
    // URI resource names are intentionally unchanged for existing sidecars.
    // These are also material surfaces and need the same height post-import.
    modelTasks.push({name, json, changed});
}

async function prepareModel(task) {
    if (task.changed) {
        const {binary} = parseModel(await fs.readFile(abs(source, task.name)));
        const asText = Buffer.from(JSON.stringify(task.json));
        const padded = Math.ceil(asText.length / 4) * 4;
        const header = Buffer.alloc(20);
        header.writeUInt32LE(0x46546c67, 0);
        header.writeUInt32LE(2, 4);
        header.writeUInt32LE(20 + padded + binary.length, 8);
        header.writeUInt32LE(padded, 12);
        header.writeUInt32LE(0x4e4f534a, 16);
        await fs.writeFile(abs(stage, task.name), Buffer.concat([header, asText, Buffer.alloc(padded - asText.length, 32), binary]));
    }
    // External HD textures are already GPU-compressed by their image importer.
    await settings(task.name + ".import", "params", {
        "import_script/path": JSON.stringify(sceneImport),
        "gltf/embedded_image_handling": 1,
    });
}

function hash2(x, y, seed) {
    const n = Math.imul(x + seed, 374761393) + Math.imul(y, 668265263);
    return ((Math.imul(n ^ (n >>> 13), 1274126177) >>> 24) / 255.0) - 0.5;
}
const range = x => Math.min(255, Math.max(0, Math.round(x)));

// A tile with its own relief map keeps that relief in alpha unchanged. Grain
// added to only one of the two would make the shader and the map disagree.
function enhance(pixels, width, height, style, hasPackedHeight, buildHeight, keepRelief = false) {
    const count = width * height;
    const luminance = new Uint8Array(count);
    const relief = buildHeight ? Buffer.alloc(count) : null;
    const seed = width * 19 + height * 7;
    for (let i = 0, offset = 0; i < count; i++, offset += 4) {
        luminance[i] = (54 * pixels[offset] + 183 * pixels[offset + 1] + 19 * pixels[offset + 2]) >> 8;
    }
    const soft = style === "soft";
    for (let y = 0, i = 0; y < height; y++) {
        const above = (y === 0 ? height - 1 : y - 1) * width;
        const below = (y === height - 1 ? 0 : y + 1) * width;
        const row = y * width;
        for (let x = 0; x < width; x++, i++) {
            const left = row + (x === 0 ? width - 1 : x - 1);
            const right = row + (x === width - 1 ? 0 : x + 1);
            const value = luminance[i];
            const high = value - (luminance[left] + luminance[right] + luminance[above + x] + luminance[below + x]) * 0.25;
            const coverage = hasPackedHeight ? 1 : pixels[i * 4 + 3] / 255;
            // Keep grain directional on boards and cloth. Luma masks keep
            // the fine detail subdued on highlights and strong edges.
            const broad = style === "wood" ? hash2(x, y >> 3, seed) :
                style === "fiber" ? (hash2(x, y >> 2, seed) + hash2(x >> 2, y, seed)) * 0.5 :
                    hash2(x >> 1, y >> 1, seed);
            const fine = (broad * 0.75 + hash2(x, y, seed + 17) * 0.25) *
                (soft ? 2.4 : 6.7) * (1 - 0.57 * Math.abs(value - 127) / 127);
            const lift = (Math.max(-8, Math.min(8, high * (soft ? 0.38 : 0.62))) + fine) * coverage;
            const offset = i * 4;
            pixels[offset] = range(pixels[offset] + lift);
            pixels[offset + 1] = range(pixels[offset + 1] + lift);
            pixels[offset + 2] = range(pixels[offset + 2] + lift);
            if (hasPackedHeight && !keepRelief) pixels[offset + 3] = range(pixels[offset + 3] + fine * 0.85);
            if (relief) {
                relief[i] = hasPackedHeight ? pixels[offset + 3] :
                    range(128 + (value - 128) * coverage * (soft ? 0.28 : 0.52) + high * coverage * 0.61 + fine * coverage * 1.35);
            }
        }
    }
    return relief;
}

function normalFromHeight(height, width, rows) {
    const normal = Buffer.alloc(height.length * 3);
    for (let y = 0, i = 0; y < rows; y++) {
        for (let x = 0; x < width; x++, i++) {
            const dx = (height[y * width + Math.max(0, x - 1)] - height[y * width + Math.min(width - 1, x + 1)]) / 75;
            const dy = (height[Math.min(rows - 1, y + 1) * width + x] - height[Math.max(0, y - 1) * width + x]) / 75;
            const length = Math.sqrt(1 + dx * dx + dy * dy);
            normal[i * 3] = range(128 + dx * 127 / length);
            normal[i * 3 + 1] = range(128 + dy * 127 / length);
            normal[i * 3 + 2] = range(128 + 127 / length);
        }
    }
    return normal;
}

async function writeRaw(output, bytes, width, height, channels) {
    let image = sharp(bytes, {raw: {width, height, channels}});
    const file = abs(stage, output);
    if (channels === 1) image = image.toColourspace("b-w");
    if (output.endsWith(".webp")) image = image.webp({quality: 90, alphaQuality: 100, effort: 2});
    else if (/\.jpe?g$/i.test(output)) image = image.jpeg({quality: 92, chromaSubsampling: "4:4:4"});
    else image = image.png(png);
    await image.toFile(file);
}

function outputKind(pathname) {
    return pathname.endsWith(".webp") ? "webp" : /\.jpe?g$/i.test(pathname) ? "jpg" : "png";
}

// In a painted tile the fourth channel measures depth. Filtering it as
// opacity discards the wall pigment wherever that depth reaches zero.
async function resizePackedPaint(input, width, height) {
    const raw = await sharp(input).toColourspace("srgb").raw().toBuffer({resolveWithObject: true});
    if (raw.info.channels !== 4) throw Error("A packed paint texture must have four channels.");
    const count = raw.info.width * raw.info.height;
    const rgb = Buffer.alloc(count * 3);
    const heights = Buffer.alloc(count);
    for (let i = 0; i < count; i++) {
        raw.data.copy(rgb, i * 3, i * 4, i * 4 + 3);
        heights[i] = raw.data[i * 4 + 3];
    }
    const plane = (data, channels) => sharp(data, {raw: {width: raw.info.width, height: raw.info.height, channels}})
        .resize(width, height, {kernel: "lanczos3", fit: "fill"});
    const [paint, depth] = await Promise.all([
        plane(rgb, 3).raw().toBuffer(),
        plane(heights, 1).toColourspace("b-w").raw().toBuffer(),
    ]);
    const result = Buffer.alloc(width * height * 4);
    for (let i = 0; i < depth.length; i++) {
        paint.copy(result, i * 4, i * 3, i * 3 + 3);
        result[i * 4 + 3] = depth[i];
    }
    return result;
}

async function bakeGroup(group, manifest) {
    const {input, targets, role, packed, style, id, authored, normal} = group;
    const metadata = await sharp(input).metadata();
    const scale = Math.min(2, maxDimension / Math.max(metadata.width, metadata.height));
    const width = Math.floor(metadata.width * scale);
    const height = Math.floor(metadata.height * scale);
    if (scale < 2) stats.capped.push({textures: targets, input: [metadata.width, metadata.height], output: [width, height]});
    let image = sharp(input).resize(width, height, {kernel: "lanczos3", fit: "fill"});
    let color;
    let generatedHeight;
    let generatedNormal;
    let channels;
    if (role === "color") {
        image = image.toColourspace("srgb").ensureAlpha();
        color = packed && metadata.hasAlpha ? await resizePackedPaint(input, width, height) : await image.raw().toBuffer();
        generatedHeight = enhance(color, width, height, style, packed, !authored || normal, Boolean(authored));
        channels = 4;
        if (!metadata.hasAlpha) {
            const rgb = Buffer.alloc(width * height * 3);
            for (let i = 0, j = 0; i < color.length; i += 4, j += 3) {
                rgb[j] = color[i];
                rgb[j + 1] = color[i + 1];
                rgb[j + 2] = color[i + 2];
            }
            color = rgb;
            channels = 3;
        }
        if (normal && generatedHeight) generatedNormal = normalFromHeight(generatedHeight, width, height);
    } else {
        if (role === "flat" && width>=24 && height>=24) image = image.sharpen({sigma: 0.65, m1: 0.3, m2: 0.36});
        if (role === "height") image = image.toColourspace("b-w");
        const raw = await image.raw().toBuffer({resolveWithObject: true});
        color = raw.data;
        channels = raw.info.channels;
        if (role === "normal" && channels>=3) {
            for (let i=0;i<color.length;i+=channels) {
                const x=color[i]-127.5, y=color[i+1]-127.5, z=color[i+2]-127.5;
                const len=Math.max(1.0,Math.sqrt(x*x+y*y+z*z));
                color[i]=range(127.5+x*127.5/len);
                color[i+1]=range(127.5+y*127.5/len);
                color[i+2]=range(127.5+z*127.5/len);
            }
        }
    }
    const primary = targets[0];
    await writeRaw(primary, color, width, height, channels);
    let heightPath = authored;
    let normalPath = null;
    if (role === "color" && !authored) {
        heightPath = "assets/hd_heights/" + id + "_height.png";
        await writeRaw(heightPath, generatedHeight, width, height, 1);
        await textureSettings(heightPath, "height");
        stats.heightFiles++;
    }
    if (generatedNormal) {
        normalPath = "assets/hd_heights/" + id + "_normal.png";
        await writeRaw(normalPath, generatedNormal, width, height, 3);
        await textureSettings(normalPath, "normal");
        stats.normals++;
    }
    await Promise.all(targets.slice(1).map(target => fs.copyFile(abs(stage, primary), abs(stage, target))));
    await Promise.all(targets.map(async target => {
        await textureSettings(target, role);
        if (role !== "flat") stats.compressed++;
        if (heightPath) {
            manifest["res://" + target] = ["res://" + heightPath, normalPath ? "res://" + normalPath : ""];
            if (authored) stats.authoredHeightLinks++;
        }
        stats.processed++;
    }));
}

async function main() {
    await Promise.all(["assets/hd_embedded", "assets/hd_heights"].map(dir => fs.mkdir(abs(stage, dir), {recursive: true})));
    const all = await walk("assets");
    // The original TreeGen library is excluded from all shipping presets.
    // The heritage coverings, ground layers and twigs are modelled at their final
    // resolution. Their height, stone centres and import settings must stay exact.
    // The world-map swatches are one tall strip of eight layers: twice as tall would
    // no longer fit into a WebP file.
    // The gilt frames of the interface hold several pixels for every unit already, and
    // scripts/gilt_box.gd cuts them by a fixed number of pixels per unit.
    // The building cards are twice as large as the biggest place that shows them.
    const files = all.filter(name => !name.startsWith("assets/sapling-trees/") && !name.startsWith("assets/heritage/") && !name.startsWith("assets/world/ground/") && !name.startsWith("assets/ui/kit/") && !name.startsWith("assets/house_designer/period_portraits/") && name !== "assets/ui/research_buildings.webp");
    for (const f of files) if (/\.(png|jpe?g|webp)$/i.test(f)) loose.add(f);
    stats.loose = loose.size;
    for (const name of files.filter(name => name.endsWith(".glb"))) await indexModel(name);
    stats.embedded = embedded.size;
    const groups = new Map();
    async function queue(name, bytes) {
        if (samplePrefix && !name.startsWith(samplePrefix)) return;
        const role = roles.get(name) ?? defaultRole(name);
        const packed = packedHeight(name);
        const style = role === "color" ? artClass(name) : "";
        const authored = role === "color" ? relatedHeights(name).find(candidate => loose.has(candidate)) : undefined;
        const normal = role === "color" && needsNormal.has(name);
        const id = digest(Buffer.concat([Buffer.from([role, style, packed, authored ?? "", normal, outputKind(name)].join("|")), bytes])).slice(0, 26);
        if (groups.has(id)) groups.get(id).targets.push(name);
        else groups.set(id, {id, input: bytes, role, packed, style, targets: [name], authored, normal});
    }
    for (const name of loose) {
        if (!samplePrefix || name.startsWith(samplePrefix)) await queue(name, await fs.readFile(abs(source, name)));
    }
    for (const {target, bytes} of embedded.values()) await queue(target, bytes);
    const tasks = [...groups.values()];
    const manifest = {};
    let next = 0;
    let completed = 0;
    const workers = Array.from({length: 6}, async () => {
        while (next < tasks.length) {
            const group = tasks[next++];
            try {
                await bakeGroup(group,manifest);
            } catch (error) {
                stats.failures.push({targets: group.targets, error: String(error)});
                console.error("BAKE_ERROR", group.targets[0], String(error));
            }
            completed++;
            if (completed % 200 === 0) console.log("HD_PROGRESS", completed, tasks.length, stats.processed);
        }
    });
    await Promise.all(workers);
    if (!samplePrefix && stats.failures.length === 0) {
        for (const model of modelTasks) await prepareModel(model);
        for (const name of files.filter(name => name.endsWith(".svg"))) {
            await ensureTextureImport(name);
            const old = await fs.readFile(abs(source, name + ".import"), "utf8").catch(error => {
                if (error.code !== "ENOENT") throw error;
                return "";
            });
            const scale = Number(old.match(/^svg\/scale=(.+)$/m)?.[1] ?? 1);
            await settings(name + ".import", "params", {"svg/scale": scale * 2});
            stats.vectors++;
        }
        await settings("project.godot", "rendering", {"textures/vram_compression/import_etc2_astc": false});
        // Static pixel rectangles in the one authored UI atlas use HD coordinates.
        const atlas = "assets/ui/founders_shield.tres";
        const original = await fs.readFile(abs(source, atlas), "utf8");
        const updated = original.replace(/region = Rect2\(([^)]+)\)/, (_match, values) => {
            return "region = Rect2(" + values.split(",").map(value => Number(value) * 2).join(", ") + ")";
        });
        await fs.writeFile(abs(stage, atlas), updated);
    }
    await fs.writeFile(abs(stage, "assets/hd_height_manifest.json"), JSON.stringify(manifest));
    await fs.writeFile(abs(stage, "texture_bake_report.json"), JSON.stringify(stats, null, 2));
    console.log("HD_COMPLETE", JSON.stringify(stats));
    if (stats.failures.length) process.exitCode = 1;
}

main().catch(error => {
    console.error(error);
    process.exitCode = 1;
});
