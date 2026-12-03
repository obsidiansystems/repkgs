package main

import "os"

// A stat has no file index on Windows (that takes GetFileInformationByHandle). Size and mtime
// alone still catch a store path that was collected and built again, which writes it anew
func stampOf(info os.FileInfo) fileStamp {
	return fileStamp{size: info.Size(), mtime: info.ModTime().UnixNano()}
}
