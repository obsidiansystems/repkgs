//go:build !windows

package main

import "errors"

func runService(string, func(stop <-chan struct{}) error) error {
	return errors.New("--service is for Windows")
}
