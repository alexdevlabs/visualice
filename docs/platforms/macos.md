# macOS apps

visualice can catalogue a native **macOS** app: SwiftUI, AppKit, Mac Catalyst, Flutter,
.NET MAUI, Qt, Tauri, or any other stack that builds a `.app`. There is no crawl command
for it. An agent does the crawling, following the `visualice-native` skill: it reads the
app's source for every window, screen and state, writes a script that opens each one
from a fresh start, and shoots its window at a small and a large size. The shots open in
the same viewer as a website's.

It only works on **an app whose source is in the project you're working in**. An app
from the App Store, or one whose source you don't have, can't be catalogued. An app
built with Electron is crawled like a website instead: see
[Electron desktop apps](electron.md). Windows and Linux desktop apps aren't supported yet.

## Get started

In Claude Code, with the plugin installed, open the app's project and run:

```
/visualice-native
```

Or ask Claude to "screenshot every screen of this app". The agent builds the app, shows
you the plan and the shot count before shooting, writes the script as
`visualice.macos.sh` at the project root, checks every shot, and opens the viewer.
[How native capture works](../native.md) has every step, and how to rerun the script
without the agent.

## What it needs

On macOS 14 or newer:

- the Xcode command line tools (`xcode-select --install`), for the small Swift helper
  the script builds the first time to press controls and size windows;
- what the project needs to build (Xcode, Flutter, Rust for Tauri, …);
- two permissions for the app that runs the script (Terminal, iTerm, the Claude app, …),
  which only you can grant, in System Settings › Privacy & Security: **Accessibility**,
  to press controls and size the window, and **Screen & System Audio Recording**, to
  shoot it. The script checks both before it starts and says which one is missing;
- Node, which the script uses to write the run.

While it shoots, the app comes to the front and keys are sent to it, so leave the Mac
alone until it's done.

## What it does to the Mac

The script never runs your copy of the app. It copies it to `.visualice/macos/` with a
bundle id of its own (`<bundle>.visualice`), signs the copy for this Mac only, and before
each screen deletes the copy's preferences, sandbox container and saved windows and
gives it an empty home folder. So every screen starts from nothing, and your own data
for the app is never read or changed. The copy is unregistered when the script ends.

The shots are in whatever appearance the Mac is in. `APPEARANCE=dark` (or `light`)
switches the whole Mac for the run and back at the end; the agent asks before setting it.

## Screen sizes

The script shoots the app's window at two sizes, `small` (1024×720) and `large`
(1440×900), at the main display's scale. On a screen too small for a size (`large` on
a 13-inch MacBook Air with the default display setting), the window is made as big as
fits below the menu bar, and the run records that size. A screen in a window of its own
(Settings, an inspector, a timer) is shot as that window, with any open menu or popover
around it.

## Limits

- A screen needs a way in from a fresh start: launch arguments, a URL, a menu item, a
  keyboard shortcut, or a path of clicks from the first window. When one has none, the
  agent says so and can suggest a debug-only way in, but changes the app's code only
  with your yes.
- Clicks find controls by their accessibility title, label, identifier or value. UIs
  drawn on a canvas (games, Flutter without semantics) can be opened by URL or launch
  argument but not clicked by label.
- The copy has its own bundle id and signature, so iCloud, app groups, keychain groups,
  push notifications and Sign in with Apple don't work in it. `KEEP_DATA=1` shoots the
  app itself, with your data; the agent asks first.
- Menu bar extras and their menus aren't shot.
- A window smaller than its size (a fixed-size Settings window) is scaled up to the
  column's width in the viewer.

## Try it

The sample is Third Pour for Mac, the brew journal of the [Android](android.md#try-it) and
[iOS](ios.md#try-it) samples as a SwiftUI Mac app: a three-column journal with a brew's
recipe and pour chart, a shelf of beans, Insights charts, a New Brew sheet with form
errors, menus, a delete dialog, a Brew Timer window and a Settings window.
[Its catalogue](https://alexdevlabs.github.io/visualice/demo-macos/) has eight screens and
eighteen states, each in a small and a large window. Its script,
[`visualice.macos.sh`](../../samples/macos/visualice.macos.sh), opens screens with
`thirdpour://` links, menu items and keyboard shortcuts, then clicks and types its way to
each state. You need macOS 14, the
Xcode command line tools and the two permissions above:

```bash
cd samples/macos
bash build.sh                                                     # build the app (build/ is gitignored)
bash visualice.macos.sh                                           # shoot every screen into a run
npx visualice serve --site=com.visualice.thirdpour-macos --open   # open it
```
