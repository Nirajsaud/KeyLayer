## Download

| File | What it is |
|---|---|
| **KeyLayer-Setup.exe** | **Start here.** Installs KeyLayer just for you (no admin rights), with a Start menu shortcut and an uninstall entry in Settings › Apps. Nothing else to install. |
| KeyLayer-…-win-x64.zip | Portable: unzip it anywhere and run `KeyLayer.exe`. Nothing is installed. |
| SHA256SUMS.txt | Checksums, to check your download is the real one. |

**"Windows protected your PC"?** KeyLayer isn't code-signed yet, so Windows SmartScreen may warn the first time you
run it. Click **More info**, then **Run anyway**. KeyLayer is open source and sends nothing anywhere; see the
[README](https://github.com/Nirajsaud/KeyLayer#privacy) for what it does with your key presses.

## What's new in 1.3.2

Fixes, all worth having:

- **Updating:** the installer closes a running KeyLayer first, so an update goes through while it's in the tray.
- **Your shortcuts are safer:** KeyLayer keeps backups of its settings. If the file gets damaged, it goes back to the last
  good backup, keeps the damaged file and tells you.
- **No more stuck keys:** a shortcut on Shift, Ctrl, Alt or Win doesn't leave it held down, and the KeyLayer Fn key isn't
  stuck after the lock screen or an administrator prompt.
- **Typing and pasting:** two texts started right after each other no longer mix, and your clipboard is put back after
  pasting twice in a row.
- **Easier to read:** the grey text in the light theme is darker.
- **The window** always fits your screen and opens where you left it.
- The shortcut editor keeps warning you that saving will replace another shortcut, also after you cancel recording a key.

## What's new in 1.3.1

- **A logo of its own:** KeyLayer has a new logo, a Fn key in front of a mouse, for the two things it works with. You'll see
  it on the app, in the tray, in the taskbar and in the installer.

## What's new in 1.3.0

Your mouse joins in:

- **Mouse buttons:** the middle button (wheel click), the back and forward side buttons and tilting the wheel left or
  right can run shortcuts: on their own, with Ctrl / Shift / Alt / Win, or with your KeyLayer Fn key. Left and right
  click are left alone.
- **Shortcuts for one mouse:** each mouse shortcut works with every mouse or just one, so the same side button can do
  different things on two mice.
- **KeyLayer Fn combinations for one keyboard:** Caps Lock + A can open YouTube on your laptop and do something else
  on your external keyboard.
- **Keyboards & mice page:** your mice are listed next to your keyboards, and you can rename them.
- **Mice with more buttons:** Windows only knows five mouse buttons. Extra buttons reach it as keys, which KeyLayer
  catches like any key. A button that sends nothing can be given F13 to F24 in the mouse's own app. Settings › Help
  explains how.
- Still light: KeyLayer only watches the mouse while a shortcut uses a mouse button.

Updating: run the new `KeyLayer-Setup.exe`. Your shortcuts are kept.

### Also recently (1.2.3)

- A setup with KeyLayer's own look, where you can pick your KeyLayer Fn key while installing, and a friendly goodbye
  when uninstalling that asks whether to keep your shortcuts.

## What KeyLayer does

Custom shortcuts for every keyboard and mouse on your PC, including the Fn keys.

- Remap Fn and media keys (Mail, Calculator, Browser Home …) that Windows ignores, or any key or combination
- Different shortcuts per keyboard (laptop and external), and a KeyLayer Fn key (Caps Lock, Right Ctrl …)
- Mouse buttons: the middle and side buttons and the tilt wheel, on every mouse or just one
- Actions: open apps, files and websites · press a key combination · act as another key while held · type text
  (typed, key by key, or pasted) · media, volume and brightness · window and desktop controls · run a command
- Repeat while held, a clash check that warns about shortcuts Windows and apps already use, and lists of apps
  (store apps included) where shortcuts stay off
- Test keys page that shows what every key and mouse button sends, and from which keyboard or mouse
- About 1 MB of memory while it sits in the tray

See the [README](https://github.com/Nirajsaud/KeyLayer#readme) for everything it does and its known limitations.
