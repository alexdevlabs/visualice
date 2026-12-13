# macOS: building, finding screens, and per-stack notes

The script drives a Mac app the same way whatever it is written in: it launches the
built `.app` with launch arguments, opens URLs and menu bar items in it, presses
controls through the accessibility API, and shoots the app's window with
`screencapture`. What changes per stack is the build and where the screens are declared.

## Build the .app

| Project                        | Build                                                                                                                   | .app                                                |
| ------------------------------ | ----------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| Xcode (Swift, SwiftUI, AppKit) | `xcodebuild -scheme <Scheme> -configuration Debug -destination 'platform=macOS' -derivedDataPath build/visualice build` | `build/visualice/Build/Products/Debug/`             |
| Mac Catalyst                   | as Xcode, with `-destination 'platform=macOS,variant=Mac Catalyst'`                                                     | `build/visualice/Build/Products/Debug-maccatalyst/` |
| Flutter                        | `flutter build macos --debug`                                                                                           | `build/macos/Build/Products/Debug/`                 |
| .NET MAUI                      | `dotnet build -f net8.0-maccatalyst -c Debug` (the project's Mac target)                                                | `bin/Debug/net8.0-maccatalyst/maccatalyst-arm64/`   |
| Qt (CMake)                     | `cmake -B build/visualice -DCMAKE_BUILD_TYPE=Debug && cmake --build build/visualice` (`MACOSX_BUNDLE` on)               | `build/visualice/<App>.app`                         |
| Tauri                          | `npm run tauri build -- --debug --bundles app`                                                                          | `src-tauri/target/debug/bundle/macos/`              |

`xcodebuild -list` names the schemes; take the app's. The bundle identifier to shoot is
the built app's: `plutil -extract CFBundleIdentifier raw <App>.app/Contents/Info.plist`.
A debug build needs no team: when signing fails, add
`CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO` to the xcodebuild line (the script signs
its copy for this Mac anyway).

The script needs a `.app` bundle. A Swift package executable (`swift build`) or a bare
binary is not one: build the project's app target instead, or wrap the binary in one
(`<Name>.app/Contents/MacOS/<name>` plus a `Contents/Info.plist` with
`CFBundleIdentifier`, `CFBundleExecutable` and `NSPrincipalClass` = `NSApplication`).

Electron apps go to the `visualice` skill. A Tauri or Wails app can go either way: its
frontend can be crawled as a website from its dev server, or the built `.app` shot here.

## The copy it shoots

The script never runs the app itself. It copies it to `.visualice/macos/` with its own
bundle id (`<BUNDLE>.visualice`), signs the copy for this Mac only, and before every
screen deletes the copy's preferences, sandbox container and saved windows, and gives it
an empty home folder (`$APP_HOME`, through `CFFIXED_USER_HOME`). So every screen starts
from nothing, and the user's own data for the app is never read or changed.

What a copy can't share with the real app: anything tied to its bundle id or signing
team. iCloud, app groups, keychain groups, push notifications and Sign in with Apple
fail in the copy; an app that needs one of these at launch may show an error screen or
quit. Say so, and either shoot with `KEEP_DATA=1` (the app itself, with its data: ask
first, since the screens then show the user's own data and can change it) or skip those
screens. The login keychain is shared with the real app.

Test data goes in through `before_each`: copy a fixture into
`"$APP_HOME/Library/Application Support/<App>/"`, or write a default with
`defaults write <BUNDLE>.visualice key value` (sandboxed apps read defaults from their
container, so for them use launch arguments instead).

## Where the screens are

### Every stack: launch arguments, URLs, menus and shortcuts

- **Launch arguments**: `open_app -key value` puts `key` in `UserDefaults` for that
  launch, as on iOS. An app that keeps its section, tab or onboarding flag in
  `UserDefaults`/`@AppStorage` opens there with no code change
  (`open_app -selectedSection settings`). Read the code for the keys.
- **Custom URL schemes**: `CFBundleURLTypes` in the app's `Info.plist`;
  `open_link "myapp://library"`. The URL always goes to the copy, never to another app
  that owns the scheme. A SwiftUI `WindowGroup` opens each URL in a **new window** unless
  the scene says otherwise (`.handlesExternalEvents`): the script sizes and shoots that
  new window, which is usually what you want.
- **The menu bar**: most Mac screens are a menu item away. `menu File "New Window"`,
  `menu View "Show Sidebar"`; the app menu is the app's name (`menu MyApp "Settings..."`;
  `...` matches the `…` macOS shows). A menu item has to be enabled: a "Delete" that
  needs a selection is greyed out until something is selected.
- **Shortcuts**: `shortcut "cmd+,"` (Settings), `shortcut cmd+n`. They come from the
  menu items' key equivalents and SwiftUI `.keyboardShortcut`s.
- **A tap path** from the first window: `open_app; tap label "Library"`.

### SwiftUI

- Scenes: each `WindowGroup`, `Window` and `Settings` is a window; `.commands { … }`
  adds menu items (and their shortcuts); `MenuBarExtra` is a menu bar item, which the
  script can't shoot yet.
- `NavigationSplitView` sidebars: `tap label "<row text>"` selects the row.
  `TabView` on macOS is a row of tab buttons: `tap label "<tab>"`.
- States: `.sheet`, `.alert`, `.confirmationDialog`, `.popover`, `.inspector`,
  `.contextMenu` (`context_menu label "<row text>"`), `Menu` buttons (`tap label`
  opens them), `.searchable`, and `if` branches on `@State` (inline errors, empty states).
- Labels: a `Button("Save")` or `Text` is its label; `.accessibilityIdentifier("save")`
  is `tap id save`; a `TextField("Name", …)`'s placeholder is its label too.

### AppKit

- Screens are window controllers and view controllers: storyboards (`Main.storyboard`),
  XIBs, or code. The menu bar is in `MainMenu.xib`/`Main.storyboard`, and menu actions
  (`@IBAction`) show which screen each item opens.
- Preferences windows are usually a menu item (`menu <App> "Settings..."`) with toolbar
  tabs: `tap label "General"`.
- `setAccessibilityIdentifier(_:)` or the Identity inspector's identifier is `tap id`.

### Mac Catalyst

As the iOS app (see [ios.md](ios.md)) for screens and labels; the window and menus are
the Mac's. Catalyst apps take URLs and launch arguments the same way.

### Flutter

Routes as on iOS and Android (go_router and friends). Widgets reach the accessibility
tree through Flutter's semantics, as on iOS. A debug build shows the red "DEBUG" banner:
set `debugShowCheckedModeBanner: false` (ask first), or keep it and say so.

### Qt, .NET MAUI, Tauri

- Qt widgets have their accessible names (`setAccessibleName`) and object names; QML
  items their `Accessible.name`. `tap label` matches the accessible name.
- MAUI on the Mac is Catalyst: Shell routes as on iOS; `AutomationId` is `tap id`.
- Tauri and Wails draw their UI in a web view, which macOS exposes to accessibility
  like any web page: buttons and links by their text, `aria-label`s as labels.

## Pressing, typing and the outline of a screen

`tap` presses the element through the accessibility API: the mouse doesn't move. A text
in a list or sidebar row selects the row; a text field gets focus. An element with no
action of its own and none above it is clicked in its middle, which does move the mouse,
as `tap_at` does. Keys and typing (`type_text`, `key`, `shortcut`) are sent to the app's
process only, so nothing lands in another app even if focus moves.

Matching ignores case and the kind of apostrophe, quote and ellipsis. A label matches
as a whole, as one of its lines, or as one comma-separated part. A label is an element's
title, description (SwiftUI puts a button's text there), placeholder, or a text's
value. When a label is on more than one element, `tap` takes a control over a text, and
an enabled one over a disabled one.

To see what a screen offers, probe it: `ONLY=/route bash visualice.macos.sh` writes an
outline next to each probe shot (`.visualice/native-probe/screenshots/…/<device>.tree.txt`),
one element per line: `Button "New brew"`, `TextField "Brew name" id=brew-name`,
`MenuItem "By name"`.

## Windows and shots

Each device in `DEVICES` is a window size in points; the shot is the window at the
screen's scale (2048×1440 for a 1024×720 window on a Retina display), title bar
included, without its shadow. A size bigger than the screen below its menu bar is cut
down to fit before the run starts, and the run records the size shot; the script says
so. A window that can't take the size (a fixed-size Settings window, a minimum size) is
shot at the size it takes; the script says so once per device. A sheet, a popover and a
menu inside the window are in the shot; a menu that reaches past the window is shot
with the part of the screen around it (other windows of the app away from the main one
are left out).

The shot is the app's front window. A screen in a second window (a timer, an
inspector window, Settings) that opens behind the main one is brought forward with
`show_window "<title>"`, the window's title as its title bar shows it.

The app has to be in front for its window to be drawn active (an inactive window has
grey traffic lights and a dim sidebar), so the script brings it to the front before
every shot, from another Space if need be. The screen is busy while it runs: tell the
user to leave the keyboard and mouse alone until it's done (about 5 seconds a shot).

## Permissions

The app that runs the script (Terminal, iTerm, the Claude app, …) needs two permissions,
which only the user can grant, in System Settings › Privacy & Security:

- **Accessibility**, to press controls and size the window;
- **Screen & System Audio Recording**, for `screencapture` to see the window. After
  turning it on, the app has to be quit and opened again.

The script checks both before it starts and stops with where to grant the missing one.
macOS may ask again for Screen Recording about once a month.

## Dark mode

A Mac app follows the Mac's appearance, and no launch argument changes that for a
SwiftUI app. By default the script shoots in whatever appearance the Mac is in.
`APPEARANCE=dark` (or `light`) switches the whole Mac for the run and back at the end:
ask the user before setting it. The other way is a debug-only launch argument in the
app (`NSApp.appearance = NSAppearance(named: .darkAqua)`), which needs a change to the
app's code: suggest it, and change it only with a yes.

## Known limits

- Menu bar extras (`MenuBarExtra`, status items) and their menus aren't shot.
- A shot smaller than its device (a fixed-size Settings window) is scaled up to the
  device's width in the viewer.
- One display: the window goes on the main display, at its scale.
