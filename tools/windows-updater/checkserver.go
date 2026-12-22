//go:build ignore

// Serves local "releases" to the updater in windows-install-check.yml.
package main

import (
	"log"
	"net/http"
	"os"
)

func main() {
	log.Fatal(http.ListenAndServe("127.0.0.1:8099", http.FileServer(http.Dir(os.Args[1]))))
}
