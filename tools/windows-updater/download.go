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
	reuse bool
}

func updatePlan(current, target asset) ([]segment, int64) {
	var offset int64
	offsets := make(map[chunk]int64, len(current.Chunks))
	for _, part := range current.Chunks {
		offsets[part] = offset
		offset += part.Size
	}
	var plan []segment
	var remoteOffset, downloadSize int64
	for _, part := range target.Chunks {
		start, reuse := offsets[part]
		if !reuse {
			start = remoteOffset
			downloadSize += part.Size
		}
		if len(plan) > 0 && plan[len(plan)-1].reuse == reuse &&
			plan[len(plan)-1].offset+plan[len(plan)-1].size == start {
			plan[len(plan)-1].size += part.Size
		} else {
			plan = append(plan, segment{byteRange{start, part.Size}, reuse})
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

func (d downloader) writeAsset(path, name, url string, target asset, oldPath string, current asset) error {
	plan, downloadSize := updatePlan(current, target)
	var old *os.File
	if downloadSize < target.Size*3/4 {
		old, _ = os.Open(oldPath)
	}
	if old != nil {
		err := d.assemble(path, name, url, target, old, plan, downloadSize)
		old.Close()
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
	return d.assemble(path, name, url, target, nil, plan, target.Size)
}

func (d downloader) assemble(path, name, url string, target asset, old *os.File, plan []segment, downloadSize int64) error {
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
		if step.reuse {
			if _, err := io.CopyN(dest, io.NewSectionReader(old, step.offset, step.size), step.size); err != nil {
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
