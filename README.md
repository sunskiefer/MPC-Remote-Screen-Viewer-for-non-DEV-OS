# MPC Remote Screen Viewer for non DEV OS

Run Akai's own MPC OS 3.10.1 Remote Screen server on a Force still on 3.9.1, with no firmware update. A MockbaMod add-on that starts the server only when the MPC Remote Screen Viewer connects. Screen and touch only, password protected, installed on the SD card.

![Akai's MPC Remote Screen Viewer](docs/viewer.webp)

Akai's code is used as it is, not rebuilt; MPC 3.10.1 itself never starts. **Download:** the ready-to-install add-on is in [Releases](../../releases) as `REMOTESCREEN-0.1.0-force-addon-armv7.zip`.

## Status (2026-12-10, version 0.1.0)

| Part | Result on the Force (3.9.1) |
| --- | --- |
| Waiter starts at boot through MockbaMod | Works |
| Akai's server starts when the viewer connects | Works |
| Picture in Akai's MPC Remote Screen Viewer | Works (DRM screen, rotation 270° found by Akai's code) |
| Login with password | Works |
| Mouse clicks as touches | Not yet: `--input all` sends mouse events, which MPC 3.9.1 ignores; next test is `--input touch,keyboard` |
| Server stops after the viewer leaves | Works in the emulator; to confirm on the Force |

Audio is not part of it: on 3.10.1 the audio comes from MPC's own master output, outside the screen server.

## Findings

Akai's server is a self-contained block (C++ namespace `remote_screen`) compiled into `/usr/bin/MPC` of Force 3.10.1. No other file in the firmware belongs to it.

### Where it lives

- Firmware: `Force-3_10_1-update.img`. The root filesystem is one xz stream starting at byte 196 of the image; it unpacks to a 475 MB ext4 image (files taken out with `debugfs rdump`).
- Program: `/usr/bin/MPC`, 117,883,068 bytes, 32-bit ARM, PIE, stripped, needs glibc 2.38 or newer (3.10.1 ships 2.39).
- The block still carries its own command-line help ("remote-screen - share this device's screen with a desktop viewer") and a full option parser. Inside MPC 3.10.1 nothing calls that parser: MPC builds the options itself and runs the server as a background thread.
- `MPC --remotescreen` is a different window mode, not the server.
- Function boundaries came from the program's `.ARM.exidx` unwind table (offset 0x6d0f798, size 0xbbe28), because the program has no symbol names.

### The addresses used (Force 3.10.1 MPC only)

| Address | What it is | How it was found |
| --- | --- | --- |
| 0x4ddc668 | Option parser: `parse(vector<string>* args, Options* out, string* msg)`, returns 0 = OK | The only function that reads the option names (`--port`, `--source`, `--max-cpu` ...) and prints the help |
| 0x4dcc788 | `RemoteScreenServer` constructor: `(this, Options&&, unique_ptr<Source>*, unique_ptr<Sink>*)` | Called by MPC's own embedded-screen setup (0x4a12e08) |
| 0x4dcce00 | `RemoteScreenServer::start(string* err)`, returns true when listening | Creates the server thread; found from the thread's vtable at 0x6e1880c |
| 0x120 bytes | Size of the server object | The `operator new` before the constructor |

With no source and no sink passed (null pointers), Akai's own init (0x4dd3254) builds them from the options: the screen source from `--source` (DRM or fbdev) and the uinput touch, mouse and keyboard devices from `--input`. That is the standalone path, and it is what this add-on uses.

### The Options block (Akai's defaults, as MPC 3.10.1 builds them)

| Offset | Field | Default |
| --- | --- | --- |
| +0x00 | port (16-bit) | 7447 |
| +0x04 | bind address (string) | "0.0.0.0" |
| +0x1c / +0x20 | max viewers / next field | 2 / -1 |
| +0x3c / +0x40 | timeouts (ms) | 5000 / 15000 |
| +0x44 | password (string) | empty |
| +0x60 | source (string) | "auto" |
| +0x78 / +0x7c | fps / idle fps | 30 / 10 |
| +0x80 | tile size | 32 |
| +0x88 | max CPU % (double) | 20.0 |
| +0x90 / +0x94 | quality level / ack window | -1 (adaptive) / 2 |
| +0xb8 / +0xbc | nice / scheduler (string) | 10 / "batch" |
| +0xe0 | name (string) | "remote-screen" |

Strings are libstdc++ `std::string` (pointer, length, 16-byte inline buffer).

### What Akai's server does

- Protocol: remote-screen v2 on TCP 7447. "RSCR" greeting, PBKDF2 key from the password (salt "remote-screen/v1", 10,000 rounds), HMAC-SHA256 proofs both ways ("RSCR-client" / "RSCR-server").
- Picture: reads the display read-only (`drm:/dev/dri/card0`, falls back to fbdev), compares 32 px tiles, sends only changed tiles.
- Compression levels: L0 zstd3, L1 zstd1, L2 lz4, L3 jpeg q85, L4 jpeg q70, L5 jpeg q50, chosen adaptively.
- Pacing: at most 2 updates in flight, waiting for the viewer's acknowledgements.
- Input: uinput devices named "remote-screen touch", "remote-screen mouse", "remote-screen keyboard".
- On a Force running 3.9.1 it opened `drm:/dev/dri/card1:crtc37` and found the panel rotation 270° from the DRM connector property by itself.
- The open protocol write-up by TheKikGen ([KikGen-MPC-remote](https://github.com/TheKikGen/KikGen-MPC-remote)) matched the server's real behaviour.

## How it works

```
Akai viewer (PC)  <-- TCP 7447 -->  rswait (waiter)  <-- 127.0.0.1:7449 -->  Akai screen server
                                    sleeps on 7447                           (3.10.1 code via rslift.so)
                                    starts the server on connect,                 |            ^
                                    stops it 5 s after the last viewer   touches (uinput)   screen (DRM, read-only)
                                                                                  v            |
                                                                             MPC 3.9.1 on the Force
```

Three small parts make Akai's code run alone on 3.9.1:

- **rslift.so (the starter, about 5 KB).** Loaded with `--preload` into the 3.10.1 MPC program by 3.10.1's own loader and libraries. Its start-up code runs before any of MPC's own, checks the signature bytes, builds Akai's default options, calls Akai's parser with the options from `options.txt`, then Akai's constructor and `start`, and never returns. MPC's audio engine, UI and menus never run.
- **rswait (the waiter, about 45 KB).** Started at boot by MockbaMod through `run_remotescreen.sh`. It holds port 7447 and uses no CPU while idle. On a viewer connection it starts Akai's server on 127.0.0.1:7449 (adding `--bind 127.0.0.1 --port 7449`), passes the bytes through both ways, and stops the server 5 seconds after the last viewer leaves.
- **The add-on folder** on the SD card: `rswait`, `rslift.so`, `options.txt` (Akai's options; `@DIR@` = the add-on folder), `password.txt`, `run_remotescreen.sh`, `manage.sh`, `NSMODULE.json`, `VERSION`, `source/`, and `akai/` (3.10.1's `MPC` plus its 38 libraries and loader).

Akai's server itself does the screen capture, the compression, the password check and the virtual input devices, exactly as on 3.10.1.

## How to build it

The build runs on Linux. Only ARMv7 binaries are built.

1. **Tools:** `xz`, `debugfs` (e2fsprogs), `readelf`, Python 3 with `capstone` and `numpy` (for reading the code), `qemu-user` (for testing), and Zig (`pip install ziglang`) as the ARM compiler.
2. **Unpack the firmware.** `xz` reports "compressed data is corrupt" at the very end (signature data after the stream); `e2fsck -fn rootfs.ext4` confirms the filesystem is complete.

    ```
    tail -c +197 Force-3_10_1-update.img | xz -dc > rootfs.ext4
    mkdir root && debugfs -R "rdump / root" rootfs.ext4
    ```

3. **Check the addresses still match.** The starter compares the first bytes at the three addresses before it calls anything (signatures are in `rslift.c`). A different MPC build needs the search done again: find the option strings, find the code that loads them, take the function start from `.ARM.exidx`.
4. **Compile the starter** (`rslift.so`, about 5 KB), linked against the 3.10.1 `libstdc++` so it starts after it:

    ```
    python3 -m ziglang cc -target arm-linux-gnueabihf.2.31 -mcpu=generic+v7a+vfp3d16-d32-neon -marm -O2 -fPIC -shared -o rslift.so rslift.c -Wl,--no-as-needed -L root/usr/lib -l:libstdc++.so.6 -s
    ```

5. **Compile the waiter** (`rswait`, about 45 KB, static, no library needs):

    ```
    python3 -m ziglang cc -target arm-linux-musleabihf -mcpu=generic+v7a+vfp3d16-d32-neon -marm -Os -static -s -o rswait rswait.c
    ```

6. **Collect Akai's files:** `root/usr/bin/MPC` into `REMOTESCREEN/akai/MPC`, and every library it needs (the `NEEDED` closure from `readelf -d`, 38 files including `ld-linux-armhf.so.3`, about 16 MB) into `REMOTESCREEN/akai/lib`, copied as real files (the SD card has no links).
7. **Add the add-on files:** `options.txt`, `NSMODULE.json`, `manage.sh`, `run_remotescreen.sh`, `VERSION`, `source/`. On-Force scripts keep Linux line endings and must pass `sh -n`; Windows .bat files get Windows line endings.
8. **Test under emulation** before anything goes near the Force: run the waiter with `RSWAIT_WRAP=/usr/bin/qemu-arm`, use Akai's test screen (`--source pattern:1280x800:ui`), and connect a protocol checker that logs in, decodes tiles and acknowledges updates.
9. **Zip** as `REMOTESCREEN-<version>-force-addon-armv7.zip`. Every changed build gets a new version number.

## How to install, use and remove it

Everything goes onto the MockbaMod SD card; the Force's own system is never changed.

### Install

1. Copy the whole `REMOTESCREEN` folder into **AddOns** on the Mockba SD card. Check that `akai/MPC` shows 112.4 MB and `akai/lib` holds 38 files.
2. Put `REMOTESCREEN/run_remotescreen.sh` into **AddOns** itself (not inside the folder). MockbaMod runs every `run_*.sh` there at boot.
3. Make the password file: one line, letters and numbers. Put it into **AddOns/REMOTESCREEN** and check the name reads exactly `password.txt`. Windows can hide an extra `.txt`, giving `password.txt.txt`; rename it if so.
4. In `options.txt`, the first line sets Akai's options. For clicks from the PC to act as touches on MPC 3.9.1, use:

    ```
    --source auto --input touch,keyboard --name Force --password-file @DIR@/password.txt
    ```

5. Restart the Force. The waiter starts about 25 seconds after MPC.

With a shell on the Force (SSH or a shell console), steps 2 and 5 can be replaced by `sh REMOTESCREEN/manage.sh ENABLE` from the AddOns folder.

### Use

1. On the PC, run Akai's **MPC Remote Screen Viewer** ([github.com/inmusic-software/mpc-remote-screen](https://github.com/inmusic-software/mpc-remote-screen); the download is in the repository, its Releases section is empty).
2. Enter the Force's IP address and the password, then **Connect**. The first connect after boot takes a few seconds while Akai's server starts.
3. Turn **Control** on (the pointer button, or F12) to touch the Force screen with the mouse or the PC's touchscreen. F11 is full screen.

### Remove

- With a shell: `sh $(cat /dev/shm/.mmPath)/AddOns/REMOTESCREEN/manage.sh UNINSTALL`, then restart.
- Without a shell: delete **AddOns/REMOTESCREEN** and **AddOns/run_remotescreen.sh** from the SD card, then restart.
- Emergency: switch off, take the MockbaMod SD card out, boot. The Force runs stock 3.9.1.

### Where to look when it does not connect

The add-on writes its messages to `/tmp/remotescreen.log` on the Force (waiter lines plus Akai's own server messages). It is cleared at every boot.

## Known issues and next fixes

| Issue | Seen | Cause | Fix |
| --- | --- | --- | --- |
| Viewer says "did not respond like a remote-screen service" after several tries | Force, 0.1.0 | The waiter fills in the add-on folder for `@DIR@` only 8 times per boot; later starts lose `--password-file`, and Akai's parser stops with "unexpected argument '127.0.0.1'" | Now: restart the Force. 0.1.1: fill it in fresh on every start |
| Mouse clicks do nothing on the Force | Force, 0.1.0 | `--input all` makes Akai's server send viewer clicks as mouse events; MPC 3.9.1 has no mouse support | Set `--input touch,keyboard` in `options.txt`. If MPC 3.9.1 does not pick up Akai's virtual touchscreen either, 0.1.1 forwards its touches into the Force's own touchscreen |
| "cannot read password file" | Force, 0.1.0 | File saved as `password.txt.txt` | Rename to `password.txt` |
| No sound in the viewer or recordings | By design | Audio on 3.10.1 comes from MPC's own master output, not from the screen server | None planned |

Not yet checked on the Force: the server stopping 5 seconds after the viewer closes, the waiter coming back after a reboot without help, and the lag figures from Akai's `--stats` line.
