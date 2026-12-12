# Developing

Notes for building, changing or releasing Key Editor. Everyday users do not need any of this;
see the [README](README.md).

## How it works

1. An event tap (public API, covered by the Accessibility permission) sees modifier changes,
   key presses, clicks and scrolls from every app. It never changes or swallows an event.
2. `TapDetector` (pure logic) turns that stream into taps: a modifier pressed and released
   within the tap length, with no other modifier held and no key, click or user scroll in
   between. Momentum scrolling does not cancel a tap.
3. A tap with an enabled rule runs its action. `SourcePicker` works out the target: toggling
   goes from English to the second language, and from anything else to English. The second
   language is the source chosen in the settings; otherwise `SourcePicker.second` takes input
   methods before layouts for other alphabets (not ASCII-capable, such as Russian), then goes
   by the order of `Locale.preferredLanguages`, then by macOS's own order. Latin layouts such
   as French, and the English mode of Japanese input methods, are never picked on their own.
   Saved settings still call the second language `chinese` and `chineseSourceID`, as in 0.1.0.
4. `Switcher` presses macOS's own **Select the previous input source** shortcut by posting
   key events at the HID level, then checks 0.25 s later that the target is selected. If not
   (possible with three or more sources), it selects the target directly. Events it posts
   carry a marker, so its own tap ignores them.
5. Letters waiting in Pinyin's composition need nothing extra: Pinyin types them out as they
   are when it is switched away from. What other input methods do with waiting text has not
   been measured.
6. Only one copy runs at a time (`OneCopy`). A second copy, say one in `build/` while the one in
   Applications runs, posts the distributed notification `org.keyeditor.app.showWindow`, which
   makes the running copy show its window, and quits. Two copies would each switch on every
   tap and undo each other. `--snapshot` runs are not affected.
7. On a MacBook with a notch, macOS hides menu-bar icons that do not fit, newest first. So the
   settings window also has Launch at Login, Pause and Quit, and opening the app again shows
   it. On macOS 26, `CGWindowListCopyWindowInfo` reports every menu-bar icon as owned by
   Control Center, so whether the icon is showing cannot be checked from outside the app.

## Measured macOS behaviour

These are not documented by Apple; they were measured on macOS 26.6 with Pinyin - Simplified
(`com.apple.inputmethod.SCIM.ITABC`) and the Canadian layout. Expect updates to change them.

1. **Pinyin ignores a lone Shift.** No built-in toggle, so nothing conflicts.
2. **Switching away from Pinyin commits the raw letters.** Marked text "hello" is inserted as
   "hello". Return does the same ("ni hao" becomes "nihao", "hello W o r l d" becomes
   "helloWorld"), but the app never needs to press it, so it can never insert a stray newline.
3. **Selecting a CJKV input method from another app is unreliable.** `TISSelectInputSource`
   changes the menu bar, but the app being typed in can keep typing Latin letters until focus
   changes (seen during measurement; also described by
   [macism](https://github.com/laishulu/macism) and the Apple developer forums). The system
   shortcut does not have this problem. When the app must select a CJKV source directly, it
   selects it, steps to the plain layout, and presses the shortcut to come back to it.
4. **Releasing ⌃ and Space at the same instant can undo the switch** a moment later (Apple
   developer forums, FB24297598: 20 ms apart was reliable). `KeyPoster` releases the
   modifiers 30 ms after the key.
5. **The shortcut is read from `com.apple.symbolichotkeys`**, entry 60 of
   `AppleSymbolicHotKeys` (`parameters` = character, key code, modifier flags). A missing entry
   means macOS's default, ⌃Space.
6. **How macOS describes its own input sources**, read with `TISCreateInputSourceList(…, true)`,
   which lists installed sources without enabling or selecting any. Vietnamese input modes say
   they are ASCII-capable; Chinese, Cantonese (`yue-Hant`), Japanese kana, Korean and
   transliteration modes say they are not. The Romaji modes of Japanese input methods say they
   are English. Layouts for other alphabets are not ASCII-capable; Latin ones such as French are.

## Layout

- `Sources/KeyEditorCore`: pure logic (tap detection, settings, source choice, shortcut
  parsing, version info).
- `Sources/KeyEditor`: menu-bar shell, welcome and settings windows, event tap, key posting,
  input-source switching.
- `Tests`: unit tests for the pure logic.
- `scripts`: build, test and icon helpers.

## Build and test

Requires macOS 14+ and the Swift 6 toolchain (Xcode or the Command Line Tools).

    ./scripts/build-app.sh
    ./scripts/test.sh

`./scripts/test.sh` works with the Command Line Tools only; plain `swift test` needs full
Xcode. `./scripts/make-icon.sh` redraws the icon. It draws each size on its own and uses no
SF Symbols, which Apple does not allow in app icons.

Builds are signed with the `CloseInMissionControl Local Signing` identity if it is in the
keychain (Close in Mission Control's `scripts/make-signing-identity.sh` creates it), so the
Accessibility grant survives rebuilds. Set `SIGNING_IDENTITY` to use another identity. Without
one, builds are ad-hoc signed and the grant must be given again after every rebuild.

Launch flags: `--welcome` forces the welcome window. `--snapshot <folder>` draws the settings
and welcome windows into PNG files without showing anything, watching the keyboard or asking
for permission, then quits. Add `-AppleLanguages "(zh-Hans)"` to check the Chinese text, and
`--second ja` (any language code, or `none`) to draw them as on a Mac with that second language.

## Releasing

1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Support/Info.plist`.
2. `./scripts/release.sh` runs the tests and builds a universal app, then writes
   `build/Key-Editor-<version>.dmg` (for people) and `.zip` (for Homebrew).
3. Push, then create a GitHub release with both files and their SHA-256 checksums.
4. In the `leyiwu/homebrew-tap` repository, update `version` and `sha256` in
   `Casks/key-editor.rb` to the zip's, and keep its `zap trash` list in step with what the app
   writes: the log folder and `~/Library/Preferences/org.keyeditor.app.plist`.

## Translations

User-facing text goes through `tr(key, english)` in `Strings.swift`. Other languages are
`Support/<language>.lproj/Localizable.strings` files with the same keys; the menu's
**Language** item can override the Mac's language. macOS names the second language ("Japanese",
"日语") in the language that the file's `language.code` gives. The Debug menu and the log stay in English.
Keep `README.zh-CN.md` in step with `README.md`.

## Diagnostics

The app appends to `~/Library/Logs/KeyEditor/app.log`. It never logs what is typed. Useful lines:

- `input sources: …; current …; select-previous shortcut ⌃Space on`, at launch and from
  **Debug → Write Input Sources to Log**.
- `tap leftShift → toggle: <from> → <to> via shortcut ⌃Space: ok`, one per switch.
- `… landed on <id>, selecting directly`, when the shortcut went to another source.
- `… changed again to <id> within a second`, when macOS undid a switch (see 4 above).
- `tap … ignored: secure input is on`: in a password field (or with Terminal's Secure
  Keyboard Entry) macOS hides key presses but not modifiers, so Shift+letter would look like a
  lone Shift. Taps are ignored while `IsSecureEventInputEnabled()` is true.
- `event tap was switched off by macOS; turned it back on`.
- `launch: another copy is already running (…)`, from a second copy that handed over and quit,
  and `a second copy was opened; showing this one's window` from the running copy.

What is stored: the settings (JSON under `settings`) and the language choice, in
`~/Library/Preferences/org.keyeditor.app.plist`.
