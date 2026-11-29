"""Load libtorrserver via ctypes, start/stop/restart, report to a result file."""
import ctypes, json, os, socket, time, urllib.request

def run(lib_path, data_dir, port, report):
    out = {"lib": lib_path}
    lib = ctypes.CDLL(lib_path)
    lib.TSStart.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_char_p]
    lib.TSStart.restype = ctypes.c_char_p
    lib.TSStop.restype = ctypes.c_char_p
    log = os.path.join(data_dir, "torrserver.log")
    for rnd in (1, 2):
        r = {"start": lib.TSStart(port, data_dir.encode(), log.encode()).decode()}
        t0 = time.time()
        for _ in range(60):
            try:
                r["echo"] = urllib.request.urlopen("http://127.0.0.1:%d/echo" % port, timeout=2).read().decode()
                r["ready_s"] = round(time.time() - t0, 2); break
            except Exception as e:
                r["echo_err"] = repr(e); time.sleep(0.5)
        r["running"] = lib.TSIsRunning()
        r["stop"] = lib.TSStop().decode()
        time.sleep(1)
        r["running_after_stop"] = lib.TSIsRunning()
        out["round%d" % rnd] = r
    report(json.dumps(out, indent=1))

if __name__ == "__main__":
    import sys
    run(sys.argv[1], sys.argv[2], 18766, print)
