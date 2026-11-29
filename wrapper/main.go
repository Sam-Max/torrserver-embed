package main

import "C"

import (
	stdlog "log"
	"os"
	"sync"

	"server"
	tslog "server/log"
	"server/settings"
)

// Embedded-host wrapper: unlike torrserverkit.StartServer it never dup2()s the
// host's stdout/stderr and binds only to loopback.

var (
	mu      sync.Mutex
	running bool
	logFile *os.File
)

//export TSStart
func TSStart(port C.int, dataDir *C.char, logPath *C.char) *C.char {
	mu.Lock()
	defer mu.Unlock()
	if running {
		return C.CString("server is already running")
	}
	dir := C.GoString(dataDir)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return C.CString(err.Error())
	}
	if p := C.GoString(logPath); p != "" {
		f, err := os.OpenFile(p, os.O_RDWR|os.O_CREATE|os.O_TRUNC, 0o644)
		if err != nil {
			return C.CString(err.Error())
		}
		logFile = f
		stdlog.SetOutput(f)
	}
	stdlog.SetFlags(stdlog.LstdFlags | stdlog.LUTC | stdlog.Lmsgprefix)
	stdlog.SetPrefix("UTC0 ")
	tslog.Init("", "") // web log disabled; no fd redirection when path is empty

	settings.Embedded = true
	settings.NoBonjour = true
	settings.Path = dir
	settings.Args = &settings.ExecArgs{
		Port:     itoa(int(port)),
		Path:     dir,
		IPs:      []string{"127.0.0.1"},
		SearchWA: true,
	}
	if err := server.Start(); err != nil {
		return C.CString(err.Error())
	}
	running = true
	go func() {
		server.WaitServer()
		mu.Lock()
		running = false
		mu.Unlock()
	}()
	return C.CString("")
}

//export TSStop
func TSStop() *C.char {
	mu.Lock()
	wasRunning := running
	mu.Unlock()
	if wasRunning {
		server.Stop()
	}
	return C.CString("")
}

//export TSIsRunning
func TSIsRunning() C.int {
	mu.Lock()
	defer mu.Unlock()
	if running {
		return 1
	}
	return 0
}

func itoa(n int) string {
	if n <= 0 {
		n = 8090
	}
	b := []byte{}
	for n > 0 {
		b = append([]byte{byte('0' + n%10)}, b...)
		n /= 10
	}
	return string(b)
}

func main() {}
