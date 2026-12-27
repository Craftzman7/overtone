# Working on Overtone

Read `README.md` first for what the app does and what each file holds. This file is what the code does not tell you.

## Commands

Needs Blood 0.0.24 and Xcode, macOS 15 or later on Apple silicon.

```sh
blood test                      # after every edit; takes seconds
blood check && blood lint       # before you finish: both must be clean
./bundle.sh                     # builds and signs build/Overtone.app
open build/Overtone.app         # never run the bare binary: macOS stops it for using Bluetooth
```

Quit the running app before rebuilding it: `osascript -e 'tell application id "local.overtone" to quit'`.

## How it fits together

- State changes only in `app.blood`: `State.act` for user actions and timers, `State.receive` for reports from the headphones. `view.blood` only draws; `protocol.blood`, `eq.blood` and `figure.blood` do no I/O.
- After each change the app asks the headphones what they now have and shows that answer. Don't assume a write worked.
- Objective-C in `mac/` stays thin: it moves bytes, samples and window facts. Meaning is worked out in Blood, where it can be tested.
- New behaviour gets a test beside it in `*_tests.blood`. For protocol changes, use bytes recorded from real headphones.

## The headphones

- Commands `C0xx` read and are answered by `40xx`. `F0xx` write and are acknowledged by `70xx`. `E0xx` and `60xx` arrive unasked.
- **Writes change someone's real headphones, and EQ is stored on them.** Read and save the current value first, and put it back after testing. Never send a write command you only guess at.
- Connecting or disconnecting a device (`F01B`) affects the owner's phone. Ask first.
- `F050` saves the advanced EQ and also switches the advanced profile on; `F04F` with `00 00` switches it off.
- `400A` says whether they are worn: bit `04` of the flags. A `6003` or `4002` push hints that it changed, but the answer can lag behind, so the app asks again for two seconds.
- `4028` lists paired devices with their Bluetooth addresses and names. Keep real ones out of tests, commits and screenshots.
- Only the Headphone (1) Pro, firmware 1.0.1.64, has been tried. Say so when you add something for another model.

## The window and the menu bar

- Closing the window only hides it (`State.shown`). Hidden means no frames, no listening and no ringing.
- The `ui` library reports Cmd+Q and log out as a window close. `mac/tray.m` takes those over so they really quit; without that, Overtone would hold up a log out.
- The menu bar icon counts as a window in `NSApp.windows`. `ot_covered` skips it, or the app would never think it is covered.

## Drawing

- One `ui` canvas takes at most 256 strokes and 128 triangles and silently drops the rest. Split a larger drawing over several canvases, as the EQ graph does.
- The picture and the wave are two images because the wave changes far more often. `Stage.paint` redraws only what changed.
- `State.pace` sets the frame rate: 33 ms while anything moves, 80 ms while only the field drifts, 250 ms when hidden. Dropping to 80 ms while dots still move looks like a stutter.
- Keep honouring Reduce Motion (`State.still`): jump to the end state, no animation.
- Look at the window after any visual change. Tests don't catch clipped text or missing lines.

## Sound

`mac/tap.m` listens through a Core Audio tap with no real device beside it. Don't add an input device: opening the headphones' microphone drops music to call quality. Samples are only measured, never saved or sent.

## Blood notes

- There is no `use`: write full names, such as `overtone.eq.Filter`.
- A closure that captures can be passed to a call but not stored in a `let`.
- `blood guide` covers the language; `blood show --docs NAME` shows one definition.

## Style

- Original design only: no Nothing logos, artwork or copied screens. Say "unofficial".
- Interface text is short, plain and lower case, with capitals for headings and buttons.
- Comments say why, in one line. Prefer the smallest change that fully works.
