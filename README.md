<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-horizontal-dark.svg">
    <img src="assets/logo-horizontal.svg" alt="KeyLayer" height="72">
  </picture>
</h1>

KeyLayer is a free, open source keyboard remapper for Windows. It gives every keyboard its own custom shortcuts,
including the Fn keys that never seemed to do anything.

Got a laptop keyboard and an external one? Each can have its own shortcuts. No Fn key? Pick a key to act as one.
Your mouse's middle and side buttons and its tilt wheel can run shortcuts too, on every mouse or just one.

![The KeyLayer window listing shortcuts, such as Caps Lock + Y to open YouTube and Mouse Back to press Ctrl + Shift + T](assets/screenshot-shortcuts.webp)

## Download

[![Download KeyLayer for Windows](https://img.shields.io/badge/Download-KeyLayer%20for%20Windows-2ea44f?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/Nirajsaud/KeyLayer/releases/latest/download/KeyLayer-Setup.exe)

Run **`KeyLayer-Setup.exe`** and click through. It installs just for you (no admin rights needed), adds KeyLayer to
the Start menu, can start it when you sign in, lets you pick your [KeyLayer Fn key](#features) on the way, and can be
removed any time from **Settings › Apps › Installed apps**. Nothing else needs installing.

Prefer not to install anything? The [Releases page](https://github.com/Nirajsaud/KeyLayer/releases/latest) also has a
**portable** version, `KeyLayer-…-win-x64.zip`: unzip it anywhere and run `KeyLayer.exe`. Keep it somewhere permanent
(not Downloads) if you turn on *Start with Windows*.

Your shortcuts are kept in `%APPDATA%\KeyLayer`, so they survive updates. To update, just run the newer setup.
When you uninstall, you're asked whether to delete them too.

### "Windows protected your PC"

KeyLayer isn't code-signed yet (signing certificates cost money), so the first time you run it Windows SmartScreen
may show **Windows protected your PC**. Click **More info**, then **Run anyway**. You only need to do this once.

Some antivirus programs are wary of any app that watches the keyboard, because keyloggers do that too. If yours
complains, you can:

- read what KeyLayer does with your key presses under [Privacy](#privacy) (nothing leaves your PC),
- check that your download matches `SHA256SUMS.txt` on the release page:
  `Get-FileHash KeyLayer-Setup.exe` in PowerShell,
- or [build it yourself](#building) from the source. Every release is built from this repository by
  [GitHub Actions](https://github.com/Nirajsaud/KeyLayer/actions), not on someone's PC.

## Features

### Shortcuts
- **Fn combos.** Many keyboards send signals like *Mail*, *Media Player* or *Browser Home* from their Fn row. Windows
  ignores most of them unless a default app is set up. KeyLayer catches them and runs your action instead.
- **Any key or combination** (a single key, or Ctrl / Shift / Alt / Win + a key), plus media, power and
  vendor-specific signals from external keyboards.
- **KeyLayer Fn key.** Your keyboard's own Fn key never reaches Windows, so Fn + H arrives as just H. Instead, make Caps
  Lock, Right Ctrl, Right Alt, Menu, Scroll Lock, Pause or Insert KeyLayer's Fn key: hold it and press another key to run
  a shortcut; tap it alone and it does its normal job. KeyLayer offers to set this up on first start, and if you capture
  a plain key while holding the keyboard's Fn key, it asks "Did you hold Fn?" and offers the fix.
- **Per keyboard.** Each shortcut works on every keyboard or just one, KeyLayer Fn combinations included, so
  Caps Lock + A can open YouTube on your laptop and do something else on your external keyboard.
- **Mouse buttons.** The middle button (wheel click), the two side buttons (back and forward) and tilting the wheel
  left or right work like keys: on their own, with Ctrl / Shift / Alt / Win, or with the KeyLayer Fn key. Each shortcut
  works with every mouse or just one. Left and right click are left alone. Mice with more buttons: see
  [Good to know](#good-to-know).
- **Key capture.** Click the key box and press the key or mouse button; KeyLayer records it and the keyboard or mouse
  it came from.
- **Per-shortcut options:** switch off the key's normal job or keep it, **repeat while held** (like holding a volume
  key), give it a name, turn it on or off, edit, delete, or "Try it now".

### Actions
- Open an app, file, folder or website (with arguments; `ms-settings:` links work too)
- Press a key combination (record it or build it from lists)
- **Act as another key:** the key is held down for as long as you hold yours, e.g. Caps Lock acting as Ctrl, or
  remapping keys for a game
- Type text, including new lines and tabs, in one of three ways: typed as characters (most apps), pressed key by key
  (games and remote desktop), or pasted (fast for long text; your clipboard is put back and the text stays out of
  clipboard history)
- Media and system controls:
  - play / pause, next, previous, stop · volume up / down, mute · screen brightness up / down
  - show desktop, Task View, screenshot, clipboard history, emoji panel
  - minimise or close the current window, previous / next virtual desktop
  - open File Explorer, Calculator, Task Manager or Windows Settings · lock the PC, sleep
- Run a command (with or without a window)
- Switch the key off

### Keyboards and mice
- Every keyboard is found at startup, without a key press: the laptop's own keyboard (with its hotkeys) as one
  **Built-in keyboard**, external USB and Bluetooth keyboards, and mouse dongles that can send keys (**receivers**).
- External mice are listed too. A mouse whose dongle also sends keys shows as one card.
- Keyboards plugged in or out are picked up on the fly; a new mouse once you open the Keyboards & mice page or a
  shortcut.
- A keyboard's card lights up ("Typing now") when you use it and shows its last key time.
- Rename keyboards and mice, and filter the shortcut list by keyboard or mouse.

### Avoiding clashes with other apps
- **Clash check:** a key you pick is rated *Won't clash*, *Might clash* or *Windows uses this*, with the reason
  (e.g. "Almost every app uses Ctrl + S to save").
- **One-click fix:** "Use Caps Lock + S instead", which also sets up the KeyLayer Fn key if you don't have one yet.
- **Turn every shortcut off in chosen apps** (games, Premiere Pro …), or **one shortcut** in chosen apps. Pick from the
  apps you have open, with their icons, or browse for a program. Store apps (Calculator, Photos …) are recognised one by
  one.
- Warnings for a key that already has a shortcut, Fn shortcuts while the Fn key is off, and power keys Windows still
  acts on.

### Test keys
- A live list of every key, signal and mouse button (middle, side and tilt): which keyboard or mouse sent it, its code,
  and whether it's a key, a media signal or a mouse button. A media key and its signal show as one entry; keys sent by software
  show as "from Windows or another app".
- **Make shortcut** straight from an entry, or jump to the shortcut a key already has.

### App
- Runs in the system tray: left-click to open, right-click for Open, Pause shortcuts and Quit.
- **Pause all shortcuts** from the tray, Settings or the status button in the sidebar.
- **Start with Windows** (quietly, in the tray). Launching it again just opens the window.
- Windows 11 look: light, dark or system theme, your accent colour, keyboard and screen reader friendly.
- A notification when an action fails, and a "Ran: …" note for the last one.
- Help answers in Settings, **Copy diagnostics** for bug reports, and a button to open the settings folder.

### Under the hood
- **Lightweight:** about 1 MB of memory in the tray. The window is built when you open it and freed when you close it,
  and it's drawn without the GPU, so the graphics driver never loads into KeyLayer. KeyLayer only watches the mouse
  while a shortcut uses a mouse button, so moving the mouse costs nothing otherwise. It only asks which mouse a button
  came from while a shortcut is limited to one mouse.
- **Self-repairing:** if Windows drops the keyboard hook (it can, silently), KeyLayer puts it back, also after sleep
  and unlocking.
- Modifiers you're still holding stay held after a shortcut types something, so you can run it again.
- Shortcuts don't run while you're typing into KeyLayer's own shortcut editor.

## Privacy

KeyLayer sees every key you press, because that's how it works, so here's exactly what it does with them:

- **Nothing leaves your PC.** There's no network code in KeyLayer at all: no updates check, no analytics, no
  telemetry. (Links you click, like "View on GitHub", or websites your shortcuts open, go through your browser.)
- **Key presses aren't saved.** They're matched against your shortcuts and forgotten. The Test keys list is only
  filled while that page is open, is never written to disk, and is gone when you close the window.
- The only files it writes are your settings (`%APPDATA%\KeyLayer\config.json`: shortcuts, keyboard names, app lists,
  theme, window position), a few backups of them in the same folder and, if you ask for it, a diagnostics report listing
  your keyboards and HID devices.
- It's open source, so you can check all of this in the code.

## Requirements

- Windows 11, 64-bit (Windows 10 should work too, but it hasn't been tested much yet)
- Nothing else: everything KeyLayer needs is included in the download.

## Getting started

1. Open **Test keys** and press your Fn combos one by one.
   - Anything that shows up there can be remapped.
   - Combos that show **nothing** are handled inside the keyboard itself (usually backlight or lighting controls),
     and no app can change them.
2. On **Shortcuts**, click **Add shortcut**, click the key box and press the key, combo or mouse button.
3. Pick a keyboard (or *Any keyboard*) and choose what it should do.

For shortcuts on ordinary keys, set up a **KeyLayer Fn key**: the first time you open KeyLayer it offers Caps Lock, or
pick another key under **Settings › KeyLayer Fn key**. Then capture shortcuts while holding it.

## Avoiding clashes with other apps

A shortcut takes over its key in every app, and apps don't tell Windows which shortcuts they use. So:

- Prefer keys no app uses: your **KeyLayer Fn key** + any key, Fn **media and launch keys** (Mail, Calculator …) and
  F13–F24.
- Watch the clash check in the shortcut editor. For a risky key it offers the same key on your Fn key in one click.
- Use **Settings › Apps** to switch every shortcut off while certain apps are in front, or a shortcut's own
  **Turn this shortcut off in these apps** option for just that one. Apps are matched by their program file
  (e.g. `Adobe Premiere Pro.exe`).

## Good to know

- Windows never sees the Fn key itself; the keyboard handles it. Fn + a key with a special job (volume, Mail …) sends
  that job as a signal, which KeyLayer can remap. Fn + an ordinary key arrives as just that key, so for those use the
  KeyLayer Fn key. Only combos that show up on the Test keys page can be remapped.
- All keyboards are detected at startup. A laptop's own keyboard and its hotkey devices are grouped as one
  **Built-in keyboard**. Mouse dongles that can also send keys are listed as **receivers**.
- The same key can do different things on different keyboards. Windows only says which keyboard a key came from when
  the key is released. So:
  - A one-keyboard shortcut on an **ordinary key** runs when you let go of the key.
  - On the other keyboards that key keeps its normal job, also on release, and holding it won't auto-repeat.
  - **Media and launch keys** (volume, play/pause, Mail, Calculator, browser keys) carry their own signal naming the
    keyboard, so they react right away.
- Mice are different: Windows names the mouse as soon as a button goes down, so a one-mouse shortcut runs right away
  and can repeat or be held.
- While KeyLayer's own window is active, Windows doesn't let it switch keys off, so shortcuts still run but the key
  also does its normal job. Everywhere else they work as set.
- Shortcuts don't fire while an app running as administrator is in front, unless KeyLayer also runs as administrator.
- If your mouse's own software (Logitech, Razer and the like) gives a side button a different job, KeyLayer
  sees what that software sends instead. Check on the Test keys page.
- **Mice with more buttons:** Windows itself only knows five mouse buttons (left, right, middle, back, forward), the
  wheel and its tilt. Extra buttons reach Windows as keys, sent by the mouse itself or by its own app, and KeyLayer
  catches them like any key. Pick the mouse's receiver in the shortcut's Keyboard box so your keyboard keeps that key's
  normal job. A button that sends nothing can be given a key no keyboard has, like F13 to F24, in the mouse's own app.

## Limitations

- Two keyboards of the exact same model can't be told apart, so they share their shortcuts.
- Two mice of the same model can't be told apart either, and a laptop's touchpad only counts as "any mouse". Only the
  middle and side buttons and the wheel's tilt can be used, not left or right click or ordinary scrolling.
- Tilting the wheel and scrolling sideways (on a touchpad or a thumb wheel) look the same to Windows, so a tilt
  shortcut for any mouse also reacts to sideways scrolling. Limit it to one mouse to avoid that.
- A shortcut limited to one keyboard on an ordinary key (KeyLayer Fn combinations included) runs when you let go
  (that's when Windows says which keyboard it was), so it can't repeat while held or act as a held key. On any
  keyboard, and for media keys and mouse buttons, both work.
- The clash check knows the shortcuts of Windows and common apps, not every app's own shortcuts.
- Games with anti-cheat that ignore all simulated input won't see typed text or keys from KeyLayer, whichever typing
  method you pick.

## Building

You need the [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0). New to the code? Start with
[How KeyLayer works](docs/how-it-works.md), and run the [tests](tests/README.md) before and after a change.

```bash
dotnet publish src/KeyLayer/KeyLayer.csproj -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o dist
```

For a version that runs without .NET installed, use `--self-contained true` and add
`-p:IncludeNativeLibrariesForSelfExtract=true`.

`KeyLayer.exe --selftest out.txt` writes what the app can see (keyboards, HID devices, hook status) to a file. That's
handy when reporting a problem.

### Releases

Every push is built by [GitHub Actions](.github/workflows/build.yml). To publish a release, update the version in
`src/KeyLayer/KeyLayer.csproj` and the notes in `.github/release-notes.md`, then push a tag:

```bash
git tag v1.2.0
```

```bash
git push origin v1.2.0
```

The workflow builds the installer (from [`installer/KeyLayer.iss`](installer/KeyLayer.iss), with
[Inno Setup](https://jrsoftware.org/isinfo.php)) and the other downloads, checks that the app starts and that it
installs and uninstalls cleanly, and publishes everything with checksums.

## More about KeyLayer

- [How I designed and built it](https://nirajsaud.com.np/work/keylayer/story)
- [How it compares with other apps](https://nirajsaud.com.np/work/keylayer/story#ch-others)

## License

[MIT](LICENSE)
