<img src="Support/icon.png" width="96" alt="App icon">

**English** | [简体中文](README.zh-CN.md)

# Key Editor

A small Mac menu-bar app: **tap Shift on its own to switch between English and your second
language**, the way Windows does it. It was made for Chinese; Japanese, Korean, Russian and
others should work too (see [Other languages](#other-languages)).

Coming from Windows, switching input languages with Control-Space feels clumsy. With Key Editor:

- Tap Shift (either one) on its own to switch between English and your second language.
- Letters you typed in Pinyin that are still waiting to be converted go out as English, and you
  are switched to English. Typed "hello" in Chinese mode? Tap Shift and you get "hello".
- Shift+letter still types a capital, Shift-click still selects, and holding Shift while you
  think, then letting go, does not switch.
- In the ⇧ menu-bar icon → **Key Settings…** you choose the key (left or right Shift, Control,
  Option or Command), what it does (switch both ways, only to English, or only to your second
  language), how short a tap must be, and which two input sources to switch between.
- Free and open source. No network access, and it never records what you type.

Needs macOS 14 or later. Developed on macOS 26.

## Install

**With Homebrew**

    brew trust --tap leyiwu/tap   # Homebrew asks you to trust third-party taps once
    brew install --cask leyiwu/tap/key-editor

**Or download it**

1. Download the `.dmg` from the
   [latest release](https://github.com/leyiwu/key-editor/releases/latest).
2. Open it and drag **Key Editor** onto the Applications folder next to it.

**First launch**

macOS will not open the app the first time. You will see **"Key Editor" Not Opened**, because
the app is not notarized by Apple (that costs a yearly fee for developers). It is safe to
continue:

1. Click **Done**, not Move to Trash.
2. Open System Settings → Privacy & Security, scroll down, and click **Open Anyway**.

(Or, in Terminal: `xattr -dr com.apple.quarantine "/Applications/Key Editor.app"`)

A welcome window then asks for one permission, **Accessibility**. The app needs it to notice a
Shift pressed on its own and to press macOS's own input-source shortcut for you. The window
shows **Allowed** as soon as you switch it on.

To switch, the app presses **Select the previous input source** from System Settings →
Keyboard → Keyboard Shortcuts → Input Sources (Control-Space by default). Keep it turned on;
the settings window shows its state.

## Using it

- Tap Shift on its own, anywhere.
- Click the ⇧ icon in the menu bar to **Pause**, open **Key Settings…**, turn on **Launch at
  Login**, change the **Language**, or **Quit**.
- Can't see the ⇧ icon? On a MacBook with a notch, the menu bar only has room to the right of
  the camera, and macOS hides the icons that do not fit, newest first. Open Key Editor again
  (from Applications or Spotlight): **Key Settings** opens, and it has **Launch at Login**,
  **Pause** and **Quit** too. To bring the icon back, make room: hold ⌘ and drag a system icon
  you do not need out of the menu bar.
- While paused, the keyboard is not watched at all.

## Other languages

Key Editor picks your second language by itself: an input method first (Chinese, Japanese,
Korean, Vietnamese, Hindi…), then a keyboard layout for another alphabet (Russian, Ukrainian,
Greek, Hebrew, Arabic, Thai…). If you have several, the order in System Settings → General →
Language & Region decides. To use another one, choose it in **Key Settings…**. The actions use
its name, as in "Switch Japanese/English".

So far only Pinyin – Simplified with the Canadian layout has been tested by hand. Other
languages should switch the same way, but what happens to text still waiting to be converted
is up to their input method: with Japanese, expect kana rather than the letters you typed. If
something does not work with your language, please
[open an issue](https://github.com/leyiwu/key-editor/issues).

## Good to know

- **Third-party input methods** such as Sogou, WeChat Input or Squirrel already switch with
  Shift. Using both switches twice: remove the Shift rows in Key Settings, or pause Key Editor.
- **Password fields**: macOS hides keystrokes from all apps there, so Shift does nothing
  (password fields only take English anyway).
- **Three or more input sources**: the app tries the system shortcut first and, if that lands
  somewhere else, selects the target directly.
- **Privacy**: the app only looks at modifier keys going down and up and at whether anything
  else happened in between. It never records which keys you press. Its log,
  `~/Library/Logs/KeyEditor/app.log`, says which key was tapped and which input source it
  switched from and to, and never leaves your Mac.

## Uninstall

1. Click the ⇧ icon in the menu bar, or open Key Editor again for its **Key Settings** window.
   If **Launch at Login** is on, turn it off. Then choose **Quit**.
2. Delete the app. Either drag **Key Editor** from Applications to the Trash, or, if you
   installed it with Homebrew:

       brew uninstall --cask --zap key-editor

3. Remove its permission: System Settings → Privacy & Security → Accessibility, select it, and
   click **−**. Or in Terminal:

       tccutil reset Accessibility org.keyeditor.app

4. If you did not use `--zap`, also delete the log folder `~/Library/Logs/KeyEditor` and the
   preferences file `~/Library/Preferences/org.keyeditor.app.plist`.

## For developers

Building from source, how it works, the macOS behaviour it was measured against, and
diagnostics are in [DEVELOPING.md](DEVELOPING.md).

## License

MIT. See [LICENSE](LICENSE).
