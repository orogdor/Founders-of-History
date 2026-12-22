package main

import (
	"bufio"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

const gameFolder = "Founders-of-History-Game"

type installation struct {
	path string
	info manifest
	// False when a file is missing or cut short, so that it needs a repair.
	complete bool
}

func installedVersions(root string) []installation {
	entries, _ := os.ReadDir(root)
	var versions []installation
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		dir := filepath.Join(root, entry.Name())
		file, err := os.Open(filepath.Join(dir, manifestFile))
		if err != nil {
			continue
		}
		info, err := readManifest(file)
		file.Close()
		if err == nil && info.dirName() == entry.Name() {
			versions = append(versions, installation{dir, info, filesPresent(dir, info)})
		}
	}
	return versions
}

func sizeMatches(dir, name string, a asset) bool {
	info, err := os.Stat(filepath.Join(dir, name))
	return err == nil && info.Mode().IsRegular() && info.Size() == a.Size
}

func filesPresent(dir string, info manifest) bool {
	for _, file := range info.files() {
		if !sizeMatches(dir, file.name, file.asset) {
			return false
		}
	}
	return true
}

func install(root string, active installation, target manifest, d downloader) (installation, error) {
	stage, err := os.MkdirTemp(root, ".download-")
	if err != nil {
		return active, err
	}
	defer os.RemoveAll(stage)
	var installed []*installedFile
	defer func() {
		for _, file := range installed {
			file.file.Close()
		}
	}()
	for _, file := range active.info.files() {
		if !sizeMatches(active.path, file.name, file.asset) {
			continue
		}
		path := filepath.Join(active.path, file.name)
		if open, err := os.Open(path); err == nil {
			installed = append(installed, &installedFile{path, file.asset, open})
		}
	}
	for _, file := range target.files() {
		if err := d.writeAsset(filepath.Join(stage, file.name), file.name, target.url(file.name), file.asset, installed); err != nil {
			return active, err
		}
	}
	// Windows does not move a folder while a file in it is open.
	for _, file := range installed {
		file.file.Close()
	}
	installed = nil

	data, err := json.Marshal(target)
	if err != nil {
		return active, err
	}
	if err := os.WriteFile(filepath.Join(stage, manifestFile), data, 0644); err != nil {
		return active, err
	}
	final := filepath.Join(root, target.dirName())
	if err := replaceInstallation(stage, final); err != nil {
		return active, err
	}
	return installation{final, target, true}, nil
}

// A same-revision repair may replace an installation made by an older updater.
// Keep that copy until the staged replacement has been moved into place.
func replaceInstallation(stage, final string) error {
	if _, err := os.Stat(final); errors.Is(err, os.ErrNotExist) {
		return os.Rename(stage, final)
	} else if err != nil {
		return err
	}
	backup, err := os.MkdirTemp(filepath.Dir(final), ".previous-")
	if err != nil {
		return err
	}
	previous := filepath.Join(backup, "game")
	if err := os.Rename(final, previous); err != nil {
		os.Remove(backup)
		return err
	}
	if err := os.Rename(stage, final); err != nil {
		if restoreErr := os.Rename(previous, final); restoreErr != nil {
			return errors.Join(err, fmt.Errorf("previous installation is at %s: %w", previous, restoreErr))
		}
		os.Remove(backup)
		return err
	}
	os.RemoveAll(backup)
	return nil
}

func progress(name string, written, total int64) {
	if total == 0 {
		fmt.Printf("Reusing installed %s.\n", name)
		return
	}
	fmt.Printf("\r%-34s %6.1f / %.1f MiB", name, float64(written)/(1<<20), float64(total)/(1<<20))
	if written >= total {
		fmt.Println()
	}
}

func updateAndLaunch(root string, updateOnly bool, getLatest func() (manifest, error), d downloader) error {
	if err := os.MkdirAll(root, 0755); err != nil {
		return err
	}
	unlock, err := waitForLock(filepath.Join(root, ".lock"), lockPatience)
	if err != nil {
		return fmt.Errorf("could not lock the game folder, which may already be in use: %w", err)
	}
	defer unlock()
	// Left by the game when it replaced an older updater.
	os.Remove(filepath.Join(filepath.Dir(root), "Founders-of-History-Updater.exe.old"))

	entries, err := os.ReadDir(root)
	if err != nil {
		return err
	}
	for _, entry := range entries {
		if entry.IsDir() && strings.HasPrefix(entry.Name(), ".download-") {
			os.RemoveAll(filepath.Join(root, entry.Name()))
		}
	}

	versions := installedVersions(root)
	var active installation
	for _, candidate := range versions {
		if candidate.info.Revision > active.info.Revision || active.path == "" {
			active = candidate
		}
	}

	fmt.Println("Checking for the latest Founders of History build...")
	latest, err := getLatest()
	// An older updater may have installed this build without its newer files.
	needsRepair := latest.Revision == active.info.Revision && !filesPresent(active.path, latest)
	if err == nil && (latest.Revision > active.info.Revision || needsRepair) {
		fmt.Printf("Installing build %d (%s).\n", latest.Revision, latest.Commit[:8])
		active, err = install(root, active, latest, d)
	}
	if err != nil {
		if !active.complete || updateOnly {
			return err
		}
		fmt.Printf("\nUpdate unavailable (%v). Starting the installed version.\n", err)
	}
	if !active.complete {
		return errors.New("no complete version is installed")
	}
	fmt.Printf("Founders of History build %d (%s) is ready.\n", active.info.Revision, active.info.Commit[:8])
	for _, previous := range versions {
		if previous.path != active.path {
			os.RemoveAll(previous.path)
		}
	}
	if updateOnly {
		return nil
	}
	game := exec.Command(filepath.Join(active.path, gameEXE))
	game.Dir = active.path
	return game.Run()
}

// The game may start this updater just before it closes, while the updater
// that started the game still holds the lock.
const lockPatience = 30 * time.Second

func waitForLock(path string, patience time.Duration) (func(), error) {
	until := time.Now().Add(patience)
	for first := true; ; first = false {
		unlock, err := lockInstallation(path)
		if err == nil || time.Now().After(until) {
			return unlock, err
		}
		if first {
			fmt.Println("Waiting for the running game to close...")
		}
		time.Sleep(250 * time.Millisecond)
	}
}

func buildManifest(args []string) error {
	if len(args) != 3 {
		return errors.New("usage: manifest BUILD_DIRECTORY REVISION COMMIT")
	}
	revision, err := strconv.Atoi(args[1])
	if err != nil || revision <= 0 || !validHash(args[2], 40) {
		return errors.New("invalid build revision or commit")
	}
	exe, err := indexFile(filepath.Join(args[0], gameEXE))
	if err != nil {
		return err
	}
	pck, err := indexFile(filepath.Join(args[0], gamePCK))
	if err != nil {
		return err
	}
	result := manifest{Schema: 1, Revision: revision, Commit: args[2], EXE: exe, PCK: pck}
	library, err := indexFile(filepath.Join(args[0], terrainDLL))
	if err == nil {
		result.Terrain3D = &library
	} else if !errors.Is(err, os.ErrNotExist) {
		return err
	}
	packs, err := filepath.Glob(filepath.Join(args[0], packFileName("*")))
	if err != nil {
		return err
	}
	for _, path := range packs {
		pack, err := indexFile(path)
		if err != nil {
			return err
		}
		result.Packs = append(result.Packs, contentPack{filepath.Base(path), pack})
	}
	return json.NewEncoder(os.Stdout).Encode(result)
}

func splitCommand(args []string) error {
	if len(args) != 1 && len(args) != 2 {
		return errors.New("usage: split BUILD_DIRECTORY [WINDOWS_UPDATER]")
	}
	var updater []byte
	if len(args) == 2 {
		var err error
		if updater, err = os.ReadFile(args[1]); err != nil {
			return err
		}
	}
	return splitGame(args[0], updater)
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == "split" {
		if err := splitCommand(os.Args[2:]); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		return
	}
	if len(os.Args) > 1 && os.Args[1] == "manifest" {
		if err := buildManifest(os.Args[2:]); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		return
	}
	updateOnly := len(os.Args) > 1 && os.Args[1] == "--update-only"
	exe, err := os.Executable()
	if err == nil {
		// The game may have started this from its own folder, which Windows would then not let us replace.
		os.Chdir(filepath.Dir(exe))
		d := downloader{client: gameClient(45 * time.Minute), progress: progress}
		err = updateAndLaunch(filepath.Join(filepath.Dir(exe), gameFolder), updateOnly, latestManifest, d)
	}
	if err != nil {
		fmt.Fprintf(os.Stderr, "\nFounders of History updater: %v\n", err)
		if !updateOnly {
			fmt.Print("Press Enter to close.")
			bufio.NewReader(os.Stdin).ReadString('\n')
		}
		os.Exit(1)
	}
}
