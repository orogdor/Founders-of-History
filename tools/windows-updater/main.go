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
		if err == nil && info.dirName() == entry.Name() &&
			sizeMatches(dir, gameEXE, info.EXE) && sizeMatches(dir, gamePCK, info.PCK) {
			versions = append(versions, installation{dir, info})
		}
	}
	return versions
}

func sizeMatches(dir, name string, a asset) bool {
	info, err := os.Stat(filepath.Join(dir, name))
	return err == nil && info.Mode().IsRegular() && info.Size() == a.Size
}

func install(root string, active installation, target manifest, d downloader) (installation, error) {
	stage, err := os.MkdirTemp(root, ".download-")
	if err != nil {
		return active, err
	}
	defer os.RemoveAll(stage)
	for _, gameFile := range []struct {
		name     string
		previous asset
		next     asset
	}{
		{gameEXE, active.info.EXE, target.EXE},
		{gamePCK, active.info.PCK, target.PCK},
	} {
		oldPath := filepath.Join(active.path, gameFile.name)
		path := filepath.Join(stage, gameFile.name)
		if err := d.writeAsset(path, gameFile.name, target.url(gameFile.name), gameFile.next, oldPath, gameFile.previous); err != nil {
			return active, err
		}
	}

	data, err := json.Marshal(target)
	if err != nil {
		return active, err
	}
	if err := os.WriteFile(filepath.Join(stage, manifestFile), data, 0644); err != nil {
		return active, err
	}
	final := filepath.Join(root, target.dirName())
	// A previous copy with the same name can exist if a game file was removed.
	if err := os.RemoveAll(final); err != nil {
		return active, err
	}
	if err := os.Rename(stage, final); err != nil {
		return active, err
	}
	return installation{final, target}, nil
}

func progress(name string, written, total int64) {
	if total == 0 {
		fmt.Printf("Reusing installed %s.\n", name)
		return
	}
	fmt.Printf("\r%-25s %6.1f / %.1f MiB", name, float64(written)/(1<<20), float64(total)/(1<<20))
	if written >= total {
		fmt.Println()
	}
}

func updateAndLaunch(root string, updateOnly bool, getLatest func() (manifest, error), d downloader) error {
	if err := os.MkdirAll(root, 0755); err != nil {
		return err
	}
	unlock, err := lockInstallation(filepath.Join(root, ".lock"))
	if err != nil {
		return fmt.Errorf("could not lock the game folder, which may already be in use: %w", err)
	}
	defer unlock()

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
		if candidate.info.Revision > active.info.Revision {
			active = candidate
		}
	}

	fmt.Println("Checking for the latest Founders of History build...")
	latest, err := getLatest()
	if err == nil && latest.Revision > active.info.Revision {
		fmt.Printf("Installing build %d (%s).\n", latest.Revision, latest.Commit[:8])
		active, err = install(root, active, latest, d)
	}
	if err != nil {
		if active.path == "" || updateOnly {
			return err
		}
		fmt.Printf("\nUpdate unavailable (%v). Starting the installed version.\n", err)
	}
	if active.path == "" {
		return errors.New("no playable version is installed")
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
	return json.NewEncoder(os.Stdout).Encode(manifest{Schema: 1, Revision: revision, Commit: args[2], EXE: exe, PCK: pck})
}

func main() {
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
