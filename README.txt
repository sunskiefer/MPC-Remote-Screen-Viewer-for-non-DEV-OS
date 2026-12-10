REMOTESCREEN 0.1.0 - Akai's MPC OS 3.10.1 Remote Screen on a Force running 3.9.1
For your own use only: the folder REMOTESCREEN\akai holds Akai's 3.10.1 MPC program and libraries.
Do not share this zip.

WHAT IT IS
- Akai's own remote-screen server code, taken from the 3.10.1 firmware (not a rebuild).
- Only the screen part runs. MPC 3.10.1 itself never starts: a 5 KB starter (rslift.so) calls
  Akai's option parser, server constructor and start function before MPC's own start-up code,
  and checks it is the exact 3.10.1 program first.
- The Force keeps running 3.9.1. Nothing in its system is changed. Everything is on the SD card.
- Not always running: at boot only a tiny waiter (rswait) sleeps on port 7447 using no CPU.
  When a viewer connects, it starts Akai's server; 5 s after the last viewer leaves, it stops it.
- Akai's settings: 30 fps / 10 fps idle, 32 px tiles, adaptive quality, 20% of one CPU core,
  low priority (nice 10, batch). Screen only (no audio). Touch, mouse and keyboard from the viewer.

INSTALL
1. Force on, on your network, MockbaMod SD card in.
2. Double-click REMOTESCREEN-install.bat. Type the Force IP and choose a Remote Screen password.
   It copies the REMOTESCREEN folder into AddOns on the Mockba SD card and starts the waiter.
   MockbaMod starts the waiter by itself at every boot after that.

VIEW THE SCREEN
- PC: Akai's MPC Remote Screen Viewer: https://github.com/inmusic-software/mpc-remote-screen
  Unzip, run "MPC Remote Screen Viewer.exe", type the Force IP and your password, Connect.
  Turn on Control to touch the Force screen with the mouse.
- The first connection after the waiter has been idle takes a couple of seconds (server starting).

REMOVE (any one of these)
- REMOTESCREEN-uninstall.bat  (stops it, deletes AddOns\REMOTESCREEN and AddOns\run_remotescreen.sh)
- or delete those two from the SD card on your PC
- emergency: switch off, take the MockbaMod SD card out, boot - the Force is stock 3.9.1.

OTHER
- REMOTESCREEN-log.bat       shows /tmp/remotescreen.log (waiter + Akai's server messages)
- REMOTESCREEN-password.bat  changes the password
- REMOTESCREEN\options.txt   Akai's options. "--input off" = view only.
