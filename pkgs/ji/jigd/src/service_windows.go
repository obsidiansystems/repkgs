package main

// A Windows service in its own process, as Nix's `windows::runAsService`: the Service Control
// Manager calls serviceMain on a thread of its own once StartServiceCtrlDispatcherW connects,
// and the control handler on yet another. Only advapi32, so no golang.org/x/sys

import (
	"errors"
	"log"
	"os"
	"path/filepath"
	"sync"
	"syscall"
	"unsafe"
)

const (
	serviceWin32OwnProcess = 0x10
	serviceStopped         = 1
	serviceStartPending    = 2
	serviceStopPending     = 3
	serviceRunning         = 4
	serviceAcceptStop      = 1
	serviceAcceptShutdown  = 4
	controlStop            = 1
	controlInterrogate     = 4
	controlShutdown        = 5
	errorCallNotImpl       = 120
	errorServiceSpecific   = 1066
)

type serviceStatus struct {
	serviceType, currentState, controlsAccepted, win32ExitCode, serviceSpecificExitCode, checkPoint, waitHint uint32
}

var (
	advapi32                   = syscall.NewLazyDLL("advapi32.dll")
	startServiceCtrlDispatcher = advapi32.NewProc("StartServiceCtrlDispatcherW")
	registerServiceCtrlHandler = advapi32.NewProc("RegisterServiceCtrlHandlerExW")
	setServiceStatus           = advapi32.NewProc("SetServiceStatus")
	setStdHandle               = syscall.NewLazyDLL("kernel32.dll").NewProc("SetStdHandle")
)

// the one service of this process
var svc struct {
	run    func(stop <-chan struct{}) error
	stop   chan struct{}
	once   sync.Once
	handle uintptr
	err    error
}

func report(state, exitCode uint32) {
	st := serviceStatus{serviceType: serviceWin32OwnProcess, currentState: state, win32ExitCode: exitCode}
	switch state {
	case serviceRunning:
		st.controlsAccepted = serviceAcceptStop | serviceAcceptShutdown
	case serviceStartPending, serviceStopPending:
		st.waitHint = 30000
	}
	setServiceStatus.Call(svc.handle, uintptr(unsafe.Pointer(&st)))
}

func controlHandler(control, _ uint32, _, _ uintptr) uintptr {
	switch control {
	case controlStop, controlShutdown:
		report(serviceStopPending, 0)
		svc.once.Do(func() { close(svc.stop) })
		return 0
	case controlInterrogate:
		return 0
	}
	return errorCallNotImpl
}

func serviceMain(_ uint32, _ uintptr) uintptr {
	empty, _ := syscall.UTF16PtrFromString("")
	h, _, err := registerServiceCtrlHandler.Call(uintptr(unsafe.Pointer(empty)), syscall.NewCallback(controlHandler), 0)
	if h == 0 {
		svc.err = err
		return 0
	}
	svc.handle = h
	report(serviceStartPending, 0)
	report(serviceRunning, 0)
	svc.err = svc.run(svc.stop)
	var code uint32
	if svc.err != nil {
		log.Print(svc.err)
		code = errorServiceSpecific
	}
	report(serviceStopped, code)
	return 0
}

// runService runs run as the service the Service Control Manager started this process for, until
// it returns; stop is closed on a stop or shutdown control. Output, which no console takes, is
// appended to logFile
func runService(logFile string, run func(stop <-chan struct{}) error) error {
	if err := os.MkdirAll(filepath.Dir(logFile), 0o755); err != nil {
		return err
	}
	f, err := os.OpenFile(logFile, os.O_WRONLY|os.O_CREATE|os.O_APPEND, 0o644)
	if err != nil {
		return err
	}
	// also for the runtime's own crash output, which writes to the standard error handle
	for _, std := range []int32{syscall.STD_OUTPUT_HANDLE, syscall.STD_ERROR_HANDLE} {
		setStdHandle.Call(uintptr(std), f.Fd())
	}
	os.Stdout, os.Stderr = f, f
	log.SetOutput(f)

	svc.run, svc.stop = run, make(chan struct{})
	name, _ := syscall.UTF16PtrFromString("")
	table := [2]struct {
		name *uint16
		proc uintptr
	}{{name, syscall.NewCallback(serviceMain)}, {}}
	if r, _, err := startServiceCtrlDispatcher.Call(uintptr(unsafe.Pointer(&table[0]))); r == 0 {
		return errors.Join(errors.New("connecting to the Service Control Manager (was this started as a service?)"), err)
	}
	return svc.err
}
