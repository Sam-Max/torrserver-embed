# torrserver-embed

[TorrServer](https://github.com/YouROK/TorrServer) built as an **Android shared library** (`libtorrserver.so`) so Kodi addons such as [JackTorr](https://github.com/Sam-Max/plugin.video.jacktorr) can run it in-process through `ctypes`, with no external install.

## Why a library

Android 10+ forbids `execve` of binaries located in app data, so the stock TorrServer executable cannot be launched from Kodi. `dlopen` of a shared library works, but only from the app's internal storage (e.g. `/data/user/0/org.xbmc.kodi/files/`), not from `/sdcard`. The host addon must copy the `.so` there before loading it.

## C API

```c
char* TSStart(int port, char* dataDir, char* logPath);
char* TSStartAddr(int port, char* dataDir, char* logPath, char* listenIP);
char* TSStop(void);
int   TSIsRunning(void);
```

- `TSStart` starts the server on `127.0.0.1:<port>` (port <= 0 means 8090). `dataDir` holds settings/DB/cache; `logPath` is the log file (empty string = no file). Returns `""` on success, otherwise an error message.
- `TSStop` stops the server; returns `""`.
- `TSIsRunning` returns 1 if running, else 0.
- Returned strings are `malloc`ed C strings (leaking one tiny string per call is acceptable).
- `TSStartAddr` is `TSStart` with an explicit listen address: `"127.0.0.1"` (loopback only) or `"0.0.0.0"` (every interface). The server has no authentication, so `0.0.0.0` lets anyone on the network use it. An invalid address returns an error.
- `TSStart` binds loopback only. stdout/stderr of the host are never redirected. Bonjour/mDNS is off. Start/stop/start again in the same process is supported.

Python example: see `wrapper/ctypes_smoke_test.py`.

## Patches (`patches/`, applied to upstream in order)

- `0001-settings-reset-bbolt-singleton-on-close.patch` – `settings.CloseDB` resets the bbolt singleton so the server can be restarted in-process.
- `0002-web-skip-bonjour-when-embedded.patch` – adds `settings.NoBonjour`; the web server skips Bonjour when set (the wrapper sets it).

## Build

Requirements: Go (1.26+), git, Android NDK r27c (for Android targets).

```sh
NDK_TOOLCHAIN=/path/to/android-ndk-r27c/toolchains/llvm/prebuilt/linux-x86_64/bin \
  ARCHES="arm arm64" scripts/build.sh      # -> dist/libtorrserver-android-{arm,arm64}.so + SHA256SUMS
ARCHES=host scripts/build.sh               # -> dist/libtorrserver-linux-host.so (smoke test)
python3 -I wrapper/ctypes_smoke_test.py dist/libtorrserver-linux-host.so "$(mktemp -d)"
```

Env: `TORRSERVER_TAG` (default `MatriX.152`), `ARCHES`, `NDK_TOOLCHAIN`, `OUT` (default `dist/`).

## Releases

Tag `MatriX.<n>-<rev>` (e.g. `MatriX.152-1`): `MatriX.<n>` is the upstream TorrServer tag, `<rev>` our revision. Pushing the tag runs `.github/workflows/release.yml`, which publishes:

- `libtorrserver-android-arm.so` (armv7)
- `libtorrserver-android-arm64.so`
- `SHA256SUMS`

## License

GPL-3.0, see `LICENSE`. This is a derivative work of [YouROK/TorrServer](https://github.com/YouROK/TorrServer) (GPL-3.0).
