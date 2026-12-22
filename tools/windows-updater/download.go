package main

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"strconv"
	"strings"
	"time"
)

type downloader struct {
	client   *http.Client
	progress func(string, int64, int64)
}

func gameClient(timeout time.Duration) *http.Client {
	transport := http.DefaultTransport.(*http.Transport).Clone()
	transport.ResponseHeaderTimeout = 20 * time.Second
	return &http.Client{
		Timeout:   timeout,
		Transport: transport,
		CheckRedirect: func(req *http.Request, via []*http.Request) error {
			host := req.URL.Hostname()
			if len(via) >= 10 || req.URL.Scheme != "https" ||
				(host != "github.com" && !strings.HasSuffix(host, ".githubusercontent.com")) {
				return fmt.Errorf("unexpected download redirect")
			}
			return nil
		},
	}
}

func latestManifest() (manifest, error) {
	response, err := gameClient(25 * time.Second).Get(channelURL + "?check=" + strconv.FormatInt(time.Now().Unix(), 10))
	if err != nil {
		return manifest{}, err
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK {
		return manifest{}, fmt.Errorf("update check returned %s", response.Status)
	}
	return readManifest(response.Body)
}

type byteRange struct {
	offset int64
	size   int64
}

type segment struct {
	byteRange
	// The installed file to copy from, or nil to download.
	reuse *installedFile
}

// installedFile is a file of the running version whose contents may be reused.
type installedFile struct {
	path  string
	asset asset
	file  *os.File
}

type savedChunk struct {
	file   *installedFile
	offset int64
}

// updatePlan looks for unchanged parts in every installed file, so artwork
// that moved from one game file to another is not downloaded again.
func updatePlan(installed []*installedFile, target asset) ([]segment, int64) {
	saved := make(map[chunk]savedChunk)
	for _, current := range installed {
		var offset int64
		for _, part := range current.asset.Chunks {
			saved[part] = savedChunk{current, offset}
			offset += part.Size
		}
	}
	var plan []segment
	var remoteOffset, downloadSize int64
	for _, part := range target.Chunks {
		at, reuse := saved[part]
		if !reuse {
			at = savedChunk{nil, remoteOffset}
			downloadSize += part.Size
		}
		if last := len(plan) - 1; last >= 0 && plan[last].reuse == at.file && plan[last].offset+plan[last].size == at.offset {
			plan[last].size += part.Size
		} else {
			plan = append(plan, segment{byteRange{at.offset, part.Size}, at.file})
		}
		remoteOffset += part.Size
	}
	return plan, downloadSize
}

func (d downloader) fetch(url string, target asset, requested byteRange, dest io.Writer) error {
	req, err := http.NewRequest(http.MethodGet, url, nil)
	if err != nil {
		return err
	}
	req.Header.Set("Accept-Encoding", "identity")
	partial := requested.size != target.Size
	if partial {
		req.Header.Set("Range", fmt.Sprintf("bytes=%d-%d", requested.offset, requested.offset+requested.size-1))
	}
	response, err := d.client.Do(req)
	if err != nil {
		return err
	}
	defer response.Body.Close()
	if (partial && response.StatusCode != http.StatusPartialContent) ||
		(!partial && response.StatusCode != http.StatusOK) {
		return fmt.Errorf("download returned %s", response.Status)
	}
	if partial {
		expected := fmt.Sprintf("bytes %d-%d/%d", requested.offset, requested.offset+requested.size-1, target.Size)
		if response.Header.Get("Content-Range") != expected {
			return fmt.Errorf("download returned an unexpected byte range")
		}
	}
	written, err := io.Copy(dest, io.LimitReader(response.Body, requested.size+1))
	if err != nil {
		return err
	}
	if written != requested.size {
		return fmt.Errorf("download ended after %d of %d bytes", written, requested.size)
	}
	return nil
}

type downloadProgress struct {
	writer io.Writer
	name   string
	total  int64
	count  int64
	last   time.Time
	report func(string, int64, int64)
}

func (p *downloadProgress) Write(data []byte) (int, error) {
	written, err := p.writer.Write(data)
	p.count += int64(written)
	if p.count >= p.total || time.Since(p.last) >= time.Second {
		p.report(p.name, p.count, p.total)
		p.last = time.Now()
	}
	return written, err
}

func (d downloader) writeAsset(path, name, url string, target asset, installed []*installedFile) error {
	plan, downloadSize := updatePlan(installed, target)
	if downloadSize < target.Size*3/4 {
		err := d.assemble(path, name, url, target, plan, downloadSize)
		if err == nil {
			return nil
		}
		var diskError *os.PathError
		if errors.As(err, &diskError) {
			return err
		}
		fmt.Printf("Retrying %s as a full download.\n", name)
	}
	plan = []segment{{byteRange: byteRange{size: target.Size}}}
	return d.assemble(path, name, url, target, plan, target.Size)
}

func (d downloader) assemble(path, name, url string, target asset, plan []segment, downloadSize int64) error {
	file, err := os.Create(path)
	if err != nil {
		return err
	}
	defer file.Close()
	hash := sha256.New()
	dest := io.MultiWriter(file, hash)
	remote := &downloadProgress{writer: dest, name: name, total: downloadSize, report: d.progress, last: time.Now()}
	d.progress(name, 0, downloadSize)
	for _, step := range plan {
		if step.reuse != nil {
			if _, err := io.CopyN(dest, io.NewSectionReader(step.reuse.file, step.offset, step.size), step.size); err != nil {
				return err
			}
		} else if err := d.fetch(url, target, step.byteRange, remote); err != nil {
			return err
		}
	}
	if hex.EncodeToString(hash.Sum(nil)) != target.Hash {
		return fmt.Errorf("%s failed its integrity check", name)
	}
	if err := file.Sync(); err != nil {
		return err
	}
	return file.Close()
}
