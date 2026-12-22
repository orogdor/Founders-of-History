package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestInstallUpdateAndFailedDownload(t *testing.T) {
	exe := []byte("Windows game executable")
	oldPCK := []byte("unchanged beforeOLDunchanged after")
	newPCK := []byte("unchanged beforeNEW DATAunchanged after")
	first := manifest{Schema: 1, Revision: 1, Commit: strings.Repeat("a", 40), EXE: testAsset(exe), PCK: testAsset(oldPCK[:16], oldPCK[16:19], oldPCK[19:])}
	second := manifest{Schema: 1, Revision: 2, Commit: strings.Repeat("b", 40), EXE: testAsset(exe), PCK: testAsset(newPCK[:16], newPCK[16:24], newPCK[24:])}
	bad := manifest{Schema: 1, Revision: 3, Commit: strings.Repeat("c", 40), EXE: testAsset(exe), PCK: testAsset([]byte("expected package"))}

	requests := make(chan string, 10)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		name := filepath.Base(r.URL.Path)
		requests <- name + " " + r.Header.Get("Range")
		data := exe
		if name == gamePCK {
			switch {
			case strings.Contains(r.URL.Path, first.tag()):
				data = oldPCK
			case strings.Contains(r.URL.Path, second.tag()):
				data = newPCK
			default:
				data = []byte("corrupted package")
			}
		}
		http.ServeContent(w, r, name, time.Time{}, bytes.NewReader(data))
	}))
	defer server.Close()
	client := &http.Client{Transport: testTransport{server: server.URL}}
	d := downloader{client: client, progress: func(string, int64, int64) {}}
	root := t.TempDir()

	check := func(m manifest, wantError bool) {
		t.Helper()
		err := updateAndLaunch(root, true, func() (manifest, error) { return m, nil }, d)
		if (err != nil) != wantError {
			t.Fatalf("updating build %d: %v", m.Revision, err)
		}
	}
	check(first, false)
	if len(requests) != 2 {
		t.Fatalf("fresh install made %d downloads", len(requests))
	}
	<-requests
	<-requests
	check(second, false)
	if len(requests) != 1 {
		t.Fatalf("incremental update made %d downloads", len(requests))
	}
	if request := <-requests; request != gamePCK+" bytes=16-23" {
		t.Fatalf("incremental update downloaded %s", request)
	}
	check(second, false)
	if len(requests) != 0 {
		t.Fatalf("up-to-date check made %d downloads", len(requests))
	}
	check(bad, true)
	versions := installedVersions(root)
	if len(versions) != 1 || versions[0].info.Commit != second.Commit {
		t.Fatalf("failed update changed the installed version: %v", versions)
	}
	data, err := os.ReadFile(filepath.Join(versions[0].path, gamePCK))
	if err != nil || !bytes.Equal(data, newPCK) {
		t.Fatalf("installed PCK: %q, %v", data, err)
	}
}

func TestRepairsSameBuildWithoutTerrainLibrary(t *testing.T) {
	exe := []byte("game executable")
	pck := []byte("game assets")
	dll := []byte("Terrain3D library")
	legacy := manifest{Schema: 1, Revision: 7, Commit: strings.Repeat("d", 40), EXE: testAsset(exe), PCK: testAsset(pck)}
	current := legacy
	library := testAsset(dll)
	current.Terrain3D = &library
	files := map[string][]byte{gameEXE: exe, gamePCK: pck, terrainDLL: dll}
	requests := make(chan string, 8)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		name := filepath.Base(r.URL.Path)
		requests <- name
		http.ServeContent(w, r, name, time.Time{}, bytes.NewReader(files[name]))
	}))
	defer server.Close()
	d := downloader{client: &http.Client{Transport: testTransport{server: server.URL}}, progress: func(string, int64, int64) {}}
	root := t.TempDir()
	upgrade := func(m manifest) {
		t.Helper()
		if err := updateAndLaunch(root, true, func() (manifest, error) { return m, nil }, d); err != nil {
			t.Fatal(err)
		}
	}
	upgrade(legacy)
	if len(requests) != 2 {
		t.Fatalf("legacy install downloaded %d files", len(requests))
	}
	<-requests
	<-requests
	upgrade(current)
	if len(requests) != 1 || <-requests != terrainDLL {
		t.Fatal("same-revision repair should download only the new library")
	}
	upgrade(current)
	if len(requests) != 0 {
		t.Fatal("complete installation should not redownload any files")
	}
	versions := installedVersions(root)
	if len(versions) != 1 || versions[0].info.Terrain3D == nil {
		t.Fatalf("missing repaired installation: %v", versions)
	}
}

type testTransport struct{ server string }

func (t testTransport) RoundTrip(request *http.Request) (*http.Response, error) {
	local, err := http.NewRequestWithContext(request.Context(), request.Method, t.server+request.URL.Path, nil)
	if err != nil {
		return nil, err
	}
	local.Header = request.Header.Clone()
	return http.DefaultTransport.RoundTrip(local)
}

func testAsset(parts ...[]byte) asset {
	var a asset
	hash := sha256.New()
	for _, part := range parts {
		hash.Write(part)
		a.Size += int64(len(part))
		a.Chunks = append(a.Chunks, chunk{int64(len(part)), fmt.Sprintf("%x", sha256.Sum256(part))})
	}
	a.Hash = hex.EncodeToString(hash.Sum(nil))
	return a
}
