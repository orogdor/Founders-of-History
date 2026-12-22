package main

import (
	"bytes"
	"encoding/binary"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// noise is repeatable but does not compress into identical chunks.
func noise(seed uint64, size int) []byte {
	data := make([]byte, size)
	for i := range data {
		seed = seed*6364136223846793005 + 1442695040888963407
		data[i] = byte(seed >> 56)
	}
	return data
}

func exportedGame(t *testing.T, dir string, files map[string][]byte, order []string) {
	t.Helper()
	header := make([]byte, 112)
	copy(header, "GDPC")
	for i, value := range []uint32{4, 4, 7, 2, relativeBase} {
		binary.LittleEndian.PutUint32(header[4+4*i:], value)
	}
	binary.LittleEndian.PutUint64(header[24:], 112)
	var entries []packEntry
	for _, name := range order {
		entries = append(entries, added(name, files[name]))
	}
	if err := writePack(filepath.Join(dir, gamePCK), header, nil, entries); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, gameEXE), []byte("game"), 0644); err != nil {
		t.Fatal(err)
	}
}

func TestSplitKeepsEveryFileAndUpdatesCheaply(t *testing.T) {
	files := map[string][]byte{
		"scripts/main.gdc":                     noise(1, 3000),
		"assets/buildings/hall.glb.import":     []byte("[remap]\npath=\"res://.godot/imported/hall.scn\"\n"),
		".godot/imported/hall.scn":             noise(2, 9<<20),
		"assets/heritage/attire/cloak.res":     noise(3, 7<<20),
		"assets/heritage/ground/field.ctex":    noise(4, 6<<20),
		"assets/painted/people/face.ctex":      noise(5, 5<<20),
		"assets/ui/cover.ctex":                 noise(6, 2<<20),
		".godot/global_script_class_cache.cfg": []byte("list=[]"),
	}
	files["assets/buildings/copy.ctex"] = files[".godot/imported/hall.scn"]
	order := []string{"scripts/main.gdc", "assets/buildings/copy.ctex", ".godot/imported/hall.scn", "assets/buildings/hall.glb.import", "assets/heritage/attire/cloak.res",
		"assets/heritage/ground/field.ctex", "assets/painted/people/face.ctex", "assets/ui/cover.ctex", ".godot/global_script_class_cache.cfg"}
	before, after := t.TempDir(), t.TempDir()
	exportedGame(t, before, files, order)
	exportedGame(t, after, files, order)
	if err := splitGame(after, []byte("updater")); err != nil {
		t.Fatal(err)
	}
	if err := splitGame(after, nil); err == nil {
		t.Fatal("split a game that was already split")
	}
	contents := func(name string) map[string]bool {
		t.Helper()
		file, err := os.Open(filepath.Join(after, name))
		if err != nil {
			t.Fatal(err)
		}
		defer file.Close()
		pack, err := readPack(file)
		if err != nil {
			t.Fatal(err)
		}
		found := make(map[string]bool)
		for _, entry := range pack.entries {
			found[entry.path] = true
			data := make([]byte, entry.size)
			file.ReadAt(data, entry.from)
			if want, ok := files[entry.path]; ok && !bytes.Equal(data, want) {
				t.Fatalf("%s changed", entry.path)
			}
			if entry.path == packListPath {
				var list struct{ Packs []packListItem }
				if err := json.Unmarshal(data, &list); err != nil || len(list.Packs) != 3 {
					t.Fatalf("pack list: %s", data)
				}
			}
		}
		return found
	}
	for file, paths := range map[string][]string{
		gamePCK:                   {"scripts/main.gdc", "assets/ui/cover.ctex", ".godot/global_script_class_cache.cfg", packListPath, updaterPath},
		packFileName("buildings"): {".godot/imported/hall.scn", "assets/buildings/hall.glb.import", "assets/buildings/copy.ctex", packIDPath("buildings")},
		packFileName("people"):    {"assets/heritage/attire/cloak.res", "assets/painted/people/face.ctex", packIDPath("people")},
		packFileName("world"):     {"assets/heritage/ground/field.ctex", packIDPath("world")},
	} {
		found := contents(file)
		if len(found) != len(paths) {
			t.Fatalf("%s holds %v", file, found)
		}
		for _, path := range paths {
			if !found[path] {
				t.Fatalf("%s is not in %s", path, file)
			}
		}
	}

	if info, err := os.Stat(filepath.Join(after, packFileName("buildings"))); err != nil || info.Size() > 10<<20 {
		t.Fatalf("the same 9 MiB were stored twice: %v", info.Size())
	}

	// Moving from the single file to the packs reuses the installed artwork.
	describe := func(dir string, revision int, commit string) manifest {
		m := manifest{Schema: 1, Revision: revision, Commit: strings.Repeat(commit, 40)}
		index := func(name string) asset {
			a, err := indexFile(filepath.Join(dir, name))
			if err != nil {
				t.Fatal(err)
			}
			return a
		}
		m.EXE, m.PCK = index(gameEXE), index(gamePCK)
		paths, _ := filepath.Glob(filepath.Join(dir, packFileName("*")))
		for _, path := range paths {
			m.Packs = append(m.Packs, contentPack{filepath.Base(path), index(filepath.Base(path))})
		}
		return m
	}
	single, split := describe(before, 1, "a"), describe(after, 2, "b")
	var sent int64
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		dir := before
		if strings.Contains(r.URL.Path, split.tag()) {
			dir = after
		}
		data, err := os.ReadFile(filepath.Join(dir, filepath.Base(r.URL.Path)))
		if err != nil {
			http.NotFound(w, r)
			return
		}
		http.ServeContent(countingWriter{w, &sent}, r, "", time.Time{}, bytes.NewReader(data))
	}))
	defer server.Close()
	d := downloader{client: &http.Client{Transport: testTransport{server: server.URL}}, progress: func(string, int64, int64) {}}
	root := filepath.Join(t.TempDir(), gameFolder)
	update := func(m manifest) {
		t.Helper()
		sent = 0
		if err := updateAndLaunch(root, true, func() (manifest, error) { return m, nil }, d); err != nil {
			t.Fatal(err)
		}
		versions := installedVersions(root)
		if len(versions) != 1 || !versions[0].complete || versions[0].info.Revision != m.Revision {
			t.Fatalf("installed: %v", versions)
		}
	}
	update(single)
	update(split)
	if sent > 20<<20 {
		t.Fatalf("moving to content packs downloaded %d of 29 MiB", sent)
	}

	// The updater from before the packs saves a manifest without them.
	installed := installedVersions(root)[0].path
	old := split
	old.Packs = nil
	data, _ := json.Marshal(old)
	os.WriteFile(filepath.Join(installed, manifestFile), data, 0644)
	os.Remove(filepath.Join(installed, packFileName("people")))
	os.Remove(filepath.Join(installed, packFileName("world")))
	os.Remove(filepath.Join(installed, packFileName("buildings")))
	update(split)
	if sent == 0 {
		t.Fatal("missing packs were not downloaded")
	}

	// Losing one file costs that file, not the whole game.
	os.Remove(filepath.Join(installed, packFileName("world")))
	if versions := installedVersions(root); len(versions) != 1 || versions[0].complete {
		t.Fatal("a missing pack went unnoticed")
	}
	update(split)
	if sent < 6<<20 || sent > 7<<20 {
		t.Fatalf("repairing one 6 MiB pack downloaded %d bytes", sent)
	}
	update(split)
	if sent != 0 {
		t.Fatalf("a complete game downloaded %d bytes", sent)
	}
}

func TestLargeGroupsContinueInFurtherPacks(t *testing.T) {
	defer func(limit int64) { packLimit = limit }(packLimit)
	packLimit = 5 << 20
	files := map[string][]byte{
		"assets/buildings/hall.ctex": noise(1, 1<<20),
		"assets/people/coat.ctex":    noise(2, 1<<20),
		"assets/world/a.ctex":        noise(3, 3<<20),
		"assets/world/b.ctex":        noise(4, 3<<20),
		"assets/world/c.ctex":        noise(5, 1<<20),
		"assets/world/huge.ctex":     noise(6, 6<<20),
	}
	files["assets/world/z_copy_of_a.ctex"] = files["assets/world/a.ctex"]
	order := []string{"assets/buildings/hall.ctex", "assets/people/coat.ctex", "assets/world/a.ctex", "assets/world/b.ctex", "assets/world/c.ctex", "assets/world/huge.ctex", "assets/world/z_copy_of_a.ctex"}
	dir := t.TempDir()
	exportedGame(t, dir, files, order)
	if err := splitGame(dir, nil); err != nil {
		t.Fatal(err)
	}
	for name, want := range map[string]int64{"buildings": 1, "people": 1, "world": 3, "worldb": 4, "worldc": 6} {
		info, err := os.Stat(filepath.Join(dir, packFileName(name)))
		if err != nil || info.Size() < want<<20 || info.Size() > want<<20+1<<16 {
			t.Fatalf("%s: %v %v", name, info, err)
		}
		if !packName.MatchString(packFileName(name)) {
			t.Fatalf("the updater would refuse %s", name)
		}
	}
	file, err := os.Open(filepath.Join(dir, packFileName("world")))
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()
	pack, err := readPack(file)
	if err != nil || len(pack.entries) != 3 {
		t.Fatalf("the copy did not stay with its original: %v %v", pack.entries, err)
	}
}

func TestManifestRejectsUnsafePackNames(t *testing.T) {
	valid := testAsset([]byte("data"))
	for name, ok := range map[string]bool{packFileName("people"): true, "../Founders-of-History-x.pck": false, gamePCK: false, "Founders-of-History-A.pck": false} {
		m := manifest{Schema: 1, Revision: 1, Commit: strings.Repeat("a", 40), EXE: valid, PCK: valid, Packs: []contentPack{{name, valid}}}
		data, _ := json.Marshal(m)
		if _, err := readManifest(bytes.NewReader(data)); (err == nil) != ok {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestWaitsForTheRunningGame(t *testing.T) {
	path := filepath.Join(t.TempDir(), ".lock")
	unlock, err := lockInstallation(path)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := waitForLock(path, 300*time.Millisecond); err == nil {
		t.Fatal("took a lock that was held")
	}
	time.AfterFunc(400*time.Millisecond, unlock)
	second, err := waitForLock(path, 10*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	second()
}

type countingWriter struct {
	http.ResponseWriter
	total *int64
}

func (w countingWriter) Write(data []byte) (int, error) {
	*w.total += int64(len(data))
	return w.ResponseWriter.Write(data)
}
