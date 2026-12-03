//go:build !windows

package main

import (
	"os"
	"syscall"
)

func stampOf(info os.FileInfo) fileStamp {
	st := info.Sys().(*syscall.Stat_t)
	return fileStamp{ino: st.Ino, size: info.Size(), mtime: info.ModTime().UnixNano()}
}
