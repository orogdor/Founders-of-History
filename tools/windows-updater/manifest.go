package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"regexp"
	"strconv"
)

const (
	gameEXE      = "Founders-of-History.exe"
	gamePCK      = "Founders-of-History.pck"
	terrainDLL   = "libterrain.windows.release.x86_64.dll"
	manifestFile = "auto-update.json"
	maxAssetSize = 2147483647
	maxManifest  = 4 << 20
	maxPacks     = 16
)

// Fixed in published builds; the Windows end-to-end check links in a local server.
var (
	repositoryURL = "https://github.com/orogdor/Founders-of-History"
	channelURL    = "https://raw.githubusercontent.com/orogdor/Founders-of-History/windows-launcher-channel/" + manifestFile
)

var packName = regexp.MustCompile(`^Founders-of-History-[a-z]{1,24}\.pck$`)

func packFileName(name string) string { return "Founders-of-History-" + name + ".pck" }

type chunk struct {
	Size int64  `json:"size"`
	Hash string `json:"sha256"`
}

type asset struct {
	Size   int64   `json:"size"`
	Hash   string  `json:"sha256"`
	Chunks []chunk `json:"chunks"`
}

type contentPack struct {
	Name string `json:"name"`
	asset
}

// Updaters from before the content packs ignore "packs". The game then finds
// them missing, puts the current updater in place and starts it.
type manifest struct {
	Schema    int           `json:"schema"`
	Revision  int           `json:"revision"`
	Commit    string        `json:"commit"`
	EXE       asset         `json:"exe"`
	PCK       asset         `json:"pck"`
	Terrain3D *asset        `json:"terrain3d,omitempty"`
	Packs     []contentPack `json:"packs,omitempty"`
}

type releaseFile struct {
	name  string
	asset asset
}

func (m manifest) files() []releaseFile {
	files := []releaseFile{{gameEXE, m.EXE}, {gamePCK, m.PCK}}
	if m.Terrain3D != nil {
		files = append(files, releaseFile{terrainDLL, *m.Terrain3D})
	}
	for _, pack := range m.Packs {
		files = append(files, releaseFile{pack.Name, pack.asset})
	}
	return files
}

func (m manifest) tag() string {
	return "windows-game-" + m.Commit + "-" + strconv.Itoa(m.Revision)
}

func (m manifest) dirName() string {
	return strconv.Itoa(m.Revision) + "-" + m.Commit
}

func (m manifest) url(name string) string {
	return repositoryURL + "/releases/download/" + m.tag() + "/" + name
}

func validHash(value string, length int) bool {
	if len(value) != length {
		return false
	}
	for _, c := range value {
		if !(c >= '0' && c <= '9') && !(c >= 'a' && c <= 'f') {
			return false
		}
	}
	return true
}

func readManifest(r io.Reader) (manifest, error) {
	var m manifest
	data, err := io.ReadAll(io.LimitReader(r, maxManifest+1))
	if err != nil {
		return m, err
	}
	if len(data) > maxManifest {
		return m, fmt.Errorf("update information exceeds the size limit")
	}
	if err := json.Unmarshal(data, &m); err != nil {
		return m, err
	}
	if m.Schema != 1 || m.Revision <= 0 || !validHash(m.Commit, 40) {
		return m, fmt.Errorf("invalid update version")
	}
	seen := make(map[string]bool)
	for _, pack := range m.Packs {
		if !packName.MatchString(pack.Name) || seen[pack.Name] || len(m.Packs) > maxPacks {
			return m, fmt.Errorf("invalid content pack name")
		}
		seen[pack.Name] = true
	}
	for _, file := range m.files() {
		a := file.asset
		if a.Size <= 0 || a.Size > maxAssetSize || !validHash(a.Hash, 64) {
			return m, fmt.Errorf("invalid update file")
		}
		remaining := a.Size
		for _, part := range a.Chunks {
			if part.Size <= 0 || part.Size > chunkLimit || part.Size > remaining || !validHash(part.Hash, 64) {
				return m, fmt.Errorf("invalid update file segment")
			}
			remaining -= part.Size
		}
		if remaining != 0 {
			return m, fmt.Errorf("incomplete update file")
		}
	}
	return m, nil
}

func indexFile(path string) (asset, error) {
	file, err := os.Open(path)
	if err != nil {
		return asset{}, err
	}
	defer file.Close()
	info, err := file.Stat()
	if err != nil {
		return asset{}, err
	}
	if !info.Mode().IsRegular() || info.Size() <= 0 || info.Size() > maxAssetSize {
		return asset{}, fmt.Errorf("unsupported release asset size for %s", path)
	}

	allHash := sha256.New()
	var a asset
	var rolling uint64
	table := gearTable()
	buffer := make([]byte, 256<<10)
	part := make([]byte, 0, chunkLimit)
	finishChunk := func() {
		sum := sha256.Sum256(part)
		a.Chunks = append(a.Chunks, chunk{int64(len(part)), hex.EncodeToString(sum[:])})
		part = part[:0]
		rolling = 0
	}
	for {
		n, readErr := file.Read(buffer)
		a.Size += int64(n)
		allHash.Write(buffer[:n])
		for _, b := range buffer[:n] {
			part = append(part, b)
			rolling = (rolling << 1) + table[b]
			if len(part) >= chunkMinimum && (rolling&chunkMask == 0 || len(part) == chunkLimit) {
				finishChunk()
			}
		}
		if readErr == io.EOF {
			break
		}
		if readErr != nil {
			return asset{}, readErr
		}
	}
	if len(part) != 0 {
		finishChunk()
	}
	if a.Size != info.Size() {
		return asset{}, fmt.Errorf("release asset changed while indexing %s", path)
	}
	a.Hash = hex.EncodeToString(allHash.Sum(nil))
	return a, nil
}

const (
	chunkMinimum = 256 << 10
	chunkMask    = (512 << 10) - 1
	chunkLimit   = 4 << 20
)

// Gear hashing lets unchanged data retain its chunk boundaries when its offsets shift.
func gearTable() [256]uint64 {
	var table [256]uint64
	var seed uint64
	for i := range table {
		seed += 0x9e3779b97f4a7c15
		value := (seed ^ (seed >> 30)) * 0xbf58476d1ce4e5b9
		value = (value ^ (value >> 27)) * 0x94d049bb133111eb
		table[i] = value ^ (value >> 31)
	}
	return table
}
