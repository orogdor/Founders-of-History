package main

import (
	"bytes"
	"crypto/md5"
	"crypto/sha256"
	_ "embed"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
)

// Which folders of the game go to which content pack. The longest matching
// folder wins; everything else stays in the main file.
//
//go:embed packs.json
var packRules []byte

const (
	packListPath  = "content_packs.json"
	updaterPath   = "updater/Founders-of-History-Updater.exe.bin"
	packAlignment = 32
	packHeader    = 40
	relativeBase  = 2
	// GitHub accepts release files below 2 GiB. Say so well before that.
	packWarning = 1700 << 20
)

// A group of folders larger than this continues in further packs
// ("world", "worldb", "worldc"), so that HD artwork stays below GitHub's limit.
var packLimit int64 = 1500 << 20

type packEntry struct {
	path  string
	size  int64
	sum   [md5.Size]byte
	flags uint32
	from  int64  // absolute offset in the source, or -1
	data  []byte // contents of an added file
}

type packSource struct {
	header  []byte // everything before the first file
	entries []packEntry
}

// The game reads this list from the main file and mounts each pack from it.
type packListItem struct {
	Name string `json:"name"`
	File string `json:"file"`
	Size int64  `json:"size"`
	ID   string `json:"id"`
}

var importedPath = regexp.MustCompile(`(?m)^path(?:\.\w+)?="res://([^"]+)"`)

func readPack(file io.ReaderAt) (packSource, error) {
	var source packSource
	head := make([]byte, packHeader)
	if _, err := file.ReadAt(head, 0); err != nil {
		return source, err
	}
	version, flags := binary.LittleEndian.Uint32(head[4:]), binary.LittleEndian.Uint32(head[20:])
	base, directory := int64(binary.LittleEndian.Uint64(head[24:])), int64(binary.LittleEndian.Uint64(head[32:]))
	if string(head[:4]) != "GDPC" || version < 3 || version > 4 || flags != relativeBase || base < packHeader || base > 4096 {
		return source, fmt.Errorf("unsupported game package (version %d, flags %d)", version, flags)
	}
	source.header = make([]byte, base)
	if _, err := file.ReadAt(source.header, 0); err != nil {
		return source, err
	}
	reader := io.NewSectionReader(file, directory, 256<<20)
	var count uint32
	if err := binary.Read(reader, binary.LittleEndian, &count); err != nil {
		return source, err
	}
	buffered := bytes.NewBuffer(nil)
	if _, err := io.Copy(buffered, reader); err != nil {
		return source, err
	}
	for range count {
		var length uint32
		if err := binary.Read(buffered, binary.LittleEndian, &length); err != nil || length == 0 || length > 8192 {
			return source, errors.New("damaged game package directory")
		}
		name := string(bytes.TrimRight(buffered.Next(int(length)), "\x00"))
		var row struct {
			Offset, Size uint64
			Sum          [md5.Size]byte
			Flags        uint32
		}
		if err := binary.Read(buffered, binary.LittleEndian, &row); err != nil {
			return source, err
		}
		source.entries = append(source.entries, packEntry{path: name, size: int64(row.Size), sum: row.Sum, flags: row.Flags, from: base + int64(row.Offset)})
	}
	return source, nil
}

func writePack(path string, header []byte, source io.ReaderAt, entries []packEntry) error {
	file, err := os.Create(path)
	if err != nil {
		return err
	}
	defer file.Close()
	base := int64(len(header))
	if _, err := file.Write(header); err != nil {
		return err
	}
	at := base
	var directory bytes.Buffer
	binary.Write(&directory, binary.LittleEndian, uint32(len(entries)))
	padding := make([]byte, packAlignment)
	// Many models carry their own copy of the same texture. Such copies share
	// one place in the file, which Godot reads like any other entry.
	type content struct {
		sum  [md5.Size]byte
		size int64
	}
	stored := make(map[content]int64)
	list := func(entry packEntry, offset int64) {
		name := []byte(entry.path)
		for len(name)%4 != 0 {
			name = append(name, 0)
		}
		binary.Write(&directory, binary.LittleEndian, uint32(len(name)))
		directory.Write(name)
		binary.Write(&directory, binary.LittleEndian, []uint64{uint64(offset - base), uint64(entry.size)})
		directory.Write(entry.sum[:])
		binary.Write(&directory, binary.LittleEndian, entry.flags)
	}
	for _, entry := range entries {
		key := content{entry.sum, entry.size}
		if offset, ok := stored[key]; ok {
			list(entry, offset)
			continue
		}
		if gap := (packAlignment - at%packAlignment) % packAlignment; gap != 0 {
			if _, err := file.Write(padding[:gap]); err != nil {
				return err
			}
			at += gap
		}
		var contents io.Reader = bytes.NewReader(entry.data)
		if entry.from >= 0 {
			contents = io.NewSectionReader(source, entry.from, entry.size)
		}
		if _, err := io.CopyN(file, contents, entry.size); err != nil {
			return fmt.Errorf("%s: %w", entry.path, err)
		}
		stored[key] = at
		list(entry, at)
		at += entry.size
	}
	if _, err := file.Write(directory.Bytes()); err != nil {
		return err
	}
	var start [8]byte
	binary.LittleEndian.PutUint64(start[:], uint64(at))
	if _, err := file.WriteAt(start[:], 32); err != nil {
		return err
	}
	if err := file.Sync(); err != nil {
		return err
	}
	return file.Close()
}

func added(path string, data []byte) packEntry {
	return packEntry{path: path, size: int64(len(data)), sum: md5.Sum(data), from: -1, data: data}
}

func packIDPath(name string) string { return "content/" + name + ".id" }

// An imported picture or model is stored away from its source file. The
// .import or .remap file beside the source says where, so both travel together.
func packOwners(file io.ReaderAt, entries []packEntry) (map[string]string, error) {
	owner := make(map[string]string)
	for _, entry := range entries {
		name, ok := strings.CutSuffix(entry.path, ".import")
		if !ok {
			name, ok = strings.CutSuffix(entry.path, ".remap")
		}
		if !ok || entry.size > 1<<20 {
			continue
		}
		text := make([]byte, entry.size)
		if _, err := file.ReadAt(text, entry.from); err != nil {
			return nil, err
		}
		for _, match := range importedPath.FindAllSubmatch(text, -1) {
			owner[string(match[1])] = name
		}
	}
	return owner, nil
}

// divide cuts one group into packs of at most limit bytes, in the order of the
// export. Copies of the same contents stay together, where they are stored once.
func divide(entries []packEntry, limit int64) [][]packEntry {
	type content struct {
		sum  [md5.Size]byte
		size int64
	}
	home := make(map[content]int)
	parts := make([][]packEntry, 1)
	var filled int64
	for _, entry := range entries {
		key := content{entry.sum, entry.size}
		part, ok := home[key]
		if !ok {
			if filled > 0 && filled+entry.size > limit {
				parts = append(parts, nil)
				filled = 0
			}
			part = len(parts) - 1
			home[key] = part
			filled += entry.size + packAlignment
		}
		parts[part] = append(parts[part], entry)
	}
	return parts
}

// splitGame moves most artwork out of the exported main file into content
// packs beside it. The main file lists them and carries the current updater.
func splitGame(dir string, updater []byte) error {
	var rules map[string][]string
	if err := json.Unmarshal(packRules, &rules); err != nil {
		return err
	}
	mainPath := filepath.Join(dir, gamePCK)
	file, err := os.Open(mainPath)
	if err != nil {
		return err
	}
	defer file.Close()
	source, err := readPack(file)
	if err != nil {
		return err
	}
	owner, err := packOwners(file, source.entries)
	if err != nil {
		return err
	}
	groups := make(map[string][]packEntry)
	for _, entry := range source.entries {
		if entry.path == packListPath {
			return errors.New("the game package is already split")
		}
		place := entry.path
		if from, ok := owner[place]; ok {
			place = from
		}
		name, longest := "", 0
		for pack, folders := range rules {
			for _, folder := range folders {
				if len(folder) > longest && strings.HasPrefix(place, folder) {
					name, longest = pack, len(folder)
				}
			}
		}
		groups[name] = append(groups[name], entry)
	}
	names := make([]string, 0, len(rules))
	for name := range rules {
		if len(groups[name]) == 0 {
			continue // The HD surfaces exist only in the HD build.
		}
		for i, part := range divide(groups[name], packLimit) {
			whole := name
			if i > 0 {
				whole += string(rune('a' + i))
			}
			if _, taken := rules[whole]; i > 0 && taken {
				return fmt.Errorf("content pack name %q is used twice", whole)
			}
			names = append(names, whole)
			groups[whole] = part
		}
	}
	if len(names) > maxPacks {
		return fmt.Errorf("%d content packs, but the updater accepts %d", len(names), maxPacks)
	}
	sort.Strings(names)
	var list []packListItem
	for _, name := range names {
		entries := groups[name]
		digest := sha256.New()
		for _, entry := range entries {
			fmt.Fprintf(digest, "%s %d %x\n", entry.path, entry.size, entry.sum)
		}
		id := hex.EncodeToString(digest.Sum(nil))
		entries = append(entries, added(packIDPath(name), []byte(id)))
		item := packListItem{Name: name, File: packFileName(name), ID: id}
		target := filepath.Join(dir, item.File)
		if err := writePack(target, source.header, file, entries); err != nil {
			return err
		}
		info, err := os.Stat(target)
		if err != nil {
			return err
		}
		item.Size = info.Size()
		list = append(list, item)
		reportPack(item.File, len(entries), item.Size)
	}
	data, err := json.Marshal(map[string]any{"schema": 1, "packs": list})
	if err != nil {
		return err
	}
	entries := append(groups[""], added(packListPath, data))
	if len(updater) != 0 {
		entries = append(entries, added(updaterPath, updater))
	}
	stage := mainPath + ".new"
	if err := writePack(stage, source.header, file, entries); err != nil {
		return err
	}
	if err := checkSplit(file, source.entries, stage, dir, list); err != nil {
		os.Remove(stage)
		return err
	}
	file.Close()
	info, err := os.Stat(stage)
	if err != nil {
		return err
	}
	reportPack(gamePCK, len(entries), info.Size())
	for _, item := range append(list, packListItem{File: gamePCK, Size: info.Size()}) {
		if item.Size > maxAssetSize {
			os.Remove(stage)
			return fmt.Errorf("%s is too large to publish; move folders to another pack in packs.json", item.File)
		}
	}
	return os.Rename(stage, mainPath)
}

func reportPack(name string, files int, size int64) {
	fmt.Printf("%-36s %6d files %7.1f MiB\n", name, files, float64(size)/(1<<20))
	if size > packWarning {
		fmt.Printf("::warning::%s is %.0f MiB. GitHub's limit is 2048 MiB; move folders to another pack in tools/windows-updater/packs.json.\n", name, float64(size)/(1<<20))
	}
}

// Every exported file must be in exactly one of the new files, unchanged.
func checkSplit(source io.ReaderAt, before []packEntry, mainPath, dir string, list []packListItem) error {
	found := make(map[string][md5.Size]byte)
	paths := []string{mainPath}
	for _, item := range list {
		paths = append(paths, filepath.Join(dir, item.File))
	}
	for _, path := range paths {
		file, err := os.Open(path)
		if err != nil {
			return err
		}
		pack, err := readPack(file)
		if err != nil {
			file.Close()
			return fmt.Errorf("%s: %w", path, err)
		}
		for _, entry := range pack.entries {
			hash := md5.New()
			if _, err := io.Copy(hash, io.NewSectionReader(file, entry.from, entry.size)); err != nil {
				file.Close()
				return err
			}
			if _, twice := found[entry.path]; twice || !bytes.Equal(hash.Sum(nil), entry.sum[:]) {
				file.Close()
				return fmt.Errorf("%s was not stored correctly", entry.path)
			}
			found[entry.path] = entry.sum
		}
		file.Close()
	}
	for _, entry := range before {
		if sum, ok := found[entry.path]; !ok || sum != entry.sum {
			return fmt.Errorf("%s is missing after the split", entry.path)
		}
	}
	return nil
}
