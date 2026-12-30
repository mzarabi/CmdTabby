<p align="center">
  <img src="CmdTabby/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" height="128" alt="CmdTabby icon">
</p>

<h1 align="center">CmdTabby</h1>

<p align="center">
  <strong>⌘Tab, rebuilt for windows.</strong><br>
  A fast, good-looking window switcher that lists every window, not just every app, in a Liquid Glass panel you can make your own.
</p>

<p align="center">macOS 26+ · Swift &amp; AppKit · MIT</p>

---

## How it feels

```
tap ⌘⇥                  →  jump to your previous window, no panel at all
hold ⌘, tap ⇥ ⇥ ⇥       →  walk through every window, release to switch
hold ⌘, press ⇧⇥        →  walk backwards
hold ⌘, press `         →  cycle only the windows of the app you're in
hold ⌘, press W M H Q   →  close, minimize, hide or quit the selected one
hold ⌘, use the mouse   →  hover to select a window, click to switch to it
```

## Why CmdTabby

**Windows, not just apps.**
The system switcher shows one icon per app. CmdTabby shows one entry per window, so two Safari windows or three terminals are separate stops, each with its title underneath.

**Every Space.**
Windows on other desktops and fullscreen apps are listed too, and choosing one takes you to its Space. You choose how far it looks: *All Spaces*, *Visible Spaces* (the one showing on each display) or *Current Space*. Tired of the slide animation? Turn on *Switch Spaces instantly*, built on the technique from [InstantSpaceSwitcher](https://github.com/jurplel/InstantSpaceSwitcher).

**Quick when you're quick.**
A fast tap switches straight away and the panel never appears. Hold the modifiers past the show delay and it fades in. The delay is yours to set.

**Act without leaving.**
While the switcher is open, **W** closes the selected window, **M** minimizes it, **H** hides its app and **Q** quits it. Arrow keys move the selection and **Esc** cancels.

**Put windows where you want them.**
Turn on *Move windows with shortcuts* in Settings › Windows to snap the front window to halves, quarters, the middle or the whole screen, or send it to another display, with shortcuts you can change. Press a half again to cycle its size. Hold ⌘⇧ and move the pointer to drag any window, or ⌥⇧ to resize it, without aiming for the title bar. Both are off until you turn them on.

**Liquid Glass, and your look.**
The default theme is clear Liquid Glass with a soft frosted plate behind the selected icon that pours like liquid to the next one as you move (set the speed, or turn it off). Prefer something calmer? Pick Frosted or Solid, force light or dark, and tune corner radius and opacity.

**Layout and labels.**
A strip of big icons or a list with one window per row. Choose the icon size, spacing, where the panel sits and which screen it opens on. Labels are tunable too: text size, font, title alignment and position, where long titles get their ellipsis, bold selected titles and status icons for hidden or minimized windows. A live preview in Settings shows changes as you make them.

**You decide what shows.**
Sort windows by most recently used, app name, launch order or Dock order. Per app, pick *Always* (listed even with no windows, and opens the app when chosen), *With windows* (the default) or *Never*. Pin the apps you reach for most to put their windows first. Minimized windows, windows of hidden apps and running apps without windows can be included or left out.

**Native and private.**
Built in Swift and AppKit for macOS 26. CmdTabby makes no network connections and keeps its settings on your Mac. It can hide itself from screenshots, recordings and screen sharing.

## Get started

1. **Install** with Homebrew:
   ```sh
   brew install --cask mzarabi/tap/cmdtabby
   open -a CmdTabby
   ```
   Needs macOS 26+ and [Homebrew](https://brew.sh). Update with `brew upgrade --cask`. If you built CmdTabby from source before, delete `/Applications/CmdTabby.app` first.

   CmdTabby is signed with a self-signed certificate and is **not notarized by Apple**, so Apple has not checked it for malware. Installing clears the macOS quarantine flag so it can open. Install it only if you trust the source.
2. **Grant Accessibility** when asked. Until you do, the system ⌘Tab keeps working, so you're never locked out.
3. **Try it.** Press ⌘⇥. Open Settings from the menu bar icon (⌘, in its menu) to make it yours.

## Settings

| Page | What's in it |
| --- | --- |
| **General** | Accessibility status, launch at login, where CmdTabby lives (menu bar, Dock, both or neither), and hiding from screen sharing. |
| **Switcher** | The two shortcuts, show delay, hover to select, sort order, which Spaces to list, instant Space switching, and whether minimized and hidden-app windows are included. |
| **Appearance** | Theme, light or dark, liquid animation and its speed, corner radius, opacity, layout, icon size, spacing, position, screen, and labels, with a live preview. |
| **Apps** | Per-app *Always / With windows / Never* rules and pinned apps. |

The Dock icon appears whenever Settings is open, even if CmdTabby normally lives only in the menu bar. Launching CmdTabby again from Finder or Spotlight opens Settings, which is the way back in if you hide the menu bar icon or choose Neither.

## Shortcuts

| Keys | Action |
| --- | --- |
| ⌘⇥ | Switch windows (change it in Settings › Switcher) |
| ⌘⇥ with ⇧ | Go backwards |
| ⌘\` | Cycle windows of the front app |
| ← → ↑ ↓ | Move the selection |
| W | Close the selected window |
| M | Minimize the selected window |
| H | Hide the selected window's app |
| Q | Quit the selected window's app |
| Click | Switch to that window |
| Esc | Cancel |

Shortcuts must include ⌘, ⌥ or ⌃, so plain typing is never hijacked. If you move off ⌘⇥, the system switcher comes back on ⌘⇥.

## Privacy & permissions

CmdTabby needs one permission: **Accessibility**. macOS requires it to read other apps' windows and to see ⌘Tab before the system does. It uses a keyboard event tap that only reacts to your switcher shortcuts and, while the panel is open, its action keys. Nothing is recorded or sent anywhere, and CmdTabby makes no network connections.

macOS has no public API for windows on other Spaces, so finding and focusing them uses private ones (all in `PrivateAPIs.swift`). If a macOS update breaks them, CmdTabby falls back to the current Space.

## Build from source

Requirements: macOS 26+, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test       # generate the project and run unit tests
make lint       # SwiftLint, strict (brew install swiftlint)
make run        # build and launch
make install    # Release build into /Applications, then launch it
make release    # publish a GitHub release and update the Homebrew cask
make generate   # just regenerate CmdTabby.xcodeproj from project.yml
```

- `CmdTabby.xcodeproj` is generated, so don't commit it. Edit `project.yml` instead.
- macOS ties Accessibility to the app's code signature, and ad-hoc signatures change on every build. To avoid granting access again after each build, sign with a stable certificate: create a gitignored `Local.mk` containing `SIGN_IDENTITY = <your certificate name>`.

```
CmdTabby/
  main.swift                 entry point, menu bar item, app lifecycle
  HotkeyTap.swift            the keyboard event tap behind the shortcuts
  SwitcherController.swift   begin, step, commit and cancel
  SwitcherPanel.swift        the panel and its Glass, Frosted and Solid backgrounds
  SwitcherContent.swift      cells and background, shared by the panel and the live preview
  SwitcherCell.swift         one window: icon and labels
  SelectionPlateView.swift   the glass selection and its liquid animation
  GlassRimView.swift         the specular rim on the glass panel
  RexIcon.swift              the icon chosen in Rex, which macOS doesn't report
  WindowCatalog.swift        finds and orders windows
  WindowDiscovery.swift      finds windows on other Spaces
  Activator.swift            raise, close, minimize, hide and quit
  SpaceSwipe.swift           switches Spaces without the slide animation
  PrivateAPIs.swift          the private macOS APIs used for Spaces
  Preferences.swift          stored settings and general option types
  AppearanceOptions.swift    option types for the Appearance page
  Core/                      pure logic: ordering, filters, rules, shortcuts, metrics
  Settings/                  the Settings window and its pages
CmdTabbyTests/               tests for ordering, rules, shortcuts, preferences and cells
```

## License

[MIT](LICENSE) © 2026 Marcus Zarabi
