# Overtone

An unofficial macOS companion for Nothing headphones, written in [Blood](https://github.com/anomalyco/blood). It is not affiliated with Nothing.

It shows battery and firmware, and changes noise control, EQ, spatial audio, button actions, wear detection, low lag and dual connection. It can also ring the headphones, and it shows whether they are being worn.

The advanced EQ has its own editor: SOUND, then "advanced", then EDIT. Bands are saved on the headphones as you change them, and saving them also switches the advanced profile on. DEVICES lists what the headphones are paired with and connects or disconnects each one.

"Follow the music", on the SOUND tab, makes the wave between the ears move with whatever the Mac is playing. It is off until you switch it on, then stays as you left it, and macOS asks for permission the first time. The sound is only measured: it stays in a short buffer in memory and is never saved or sent.

Closing the window leaves Overtone running in the menu bar, where the headphones icon shows the battery and opens the window again. With the window closed it draws nothing and does not listen to the music. Cmd+Q, or Quit in either menu, stops it.

```sh
./bundle.sh                 # needs Blood 0.0.24 and Xcode
open build/Overtone.app     # allow Bluetooth when macOS asks
blood test
```

Start it from the `.app`: macOS stops a bare binary that uses Bluetooth. If your keychain has a code-signing certificate named "Overtone Local Signing", `bundle.sh` signs with it and macOS remembers its permissions between builds. Without one, macOS asks again after each build.

- `protocol.blood`: frames and device reports, no I/O
- `app.blood`: state and actions
- `eq.blood`: the advanced EQ's bands, limits and curve
- `view.blood`: the window
- `figure.blood`: the dithered 3D headphones and the sound around them
- `link.blood`, `mac/link.m`: CoreBluetooth transport
- `ears.blood`, `mac/tap.m`: measures the bass, mid and treble of what is playing
- `mac/tray.m`: the menu bar icon, quitting and reopening
- `main.blood`, `mac/window.m`: the run loop, which stops drawing while the window is covered

Only the Headphone (1) Pro (firmware 1.0.1.64) has been tried. Its spatial audio uses a command nobody has documented yet, so that tab is hidden for it. Protocol facts come from the [ear-web](https://github.com/radiance-project/ear-web), [BudsLink](https://github.com/maniacx/BudsLink) and [swift-nothing-ear](https://github.com/bestK1ngArthur/swift-nothing-ear) projects; no code was copied.

The type is [OpenMono](https://github.com/anomalyco/openmono), bundled under the SIL Open Font License (`fonts/OFL.txt`).
