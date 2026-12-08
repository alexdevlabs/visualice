# Native apps

visualice can catalogue a native **Android** or **iOS** app: Kotlin, Java, Jetpack
Compose, Swift, SwiftUI, UIKit, React Native, Flutter, .NET MAUI, or any other stack
that builds an APK or a Simulator app. There is no crawl command for it. An agent does
the crawling, following the `visualice-native` skill, and the shots open in the same
viewer as a website's.

It only works on **an app whose source is in the project you're working in**. The
agent reads the source to find every screen and how to open it, and builds the app
itself. An app from a store, or one whose source you don't have, can't be catalogued.

For an app whose screens are web pages (Electron, Capacitor, Ionic, Cordova), use
[Crawling apps](apps.md) instead: the full crawler works on those.

## Get started

In Claude Code, with the plugin installed, open the app's project and run:

```
/visualice-native
```

Or ask Claude to "screenshot every screen of this app". Other agents can follow
[`skills/visualice-native/SKILL.md`](../skills/visualice-native/SKILL.md) directly: it's
plain Markdown.

The agent:

1. checks the tools are there (below) and builds a debug build;
2. reads the source for the screens and how to reach each from a cold start: a deep
   link, a direct way in such as an exported activity or a launch argument, or a tap
   path from the first screen;
3. picks the states worth a shot on each screen (dialogs, sheets, menus, tabs, form
   errors, empty and filled lists) and shows you the plan and the shot count before
   shooting;
4. writes the screen list as a shell script at the project root,
   `visualice.android.sh` or `visualice.ios.sh`;
5. shoots each screen on its own, **looks at every shot**, and fixes the script until
   each one shows the right screen with nothing in the way;
6. shoots everything on a phone and a tablet, and opens the viewer.

## What it needs

**Android**, on macOS or Linux:

- the Android SDK's `adb`, and an emulator or a phone connected over USB;
- what the project needs to build (a JDK, Flutter, Node for React Native, …).

**iOS**, on macOS only:

- Xcode, with an iOS Simulator runtime;
- [AXe](https://github.com/cameroncooke/AXe) (`brew install cameroncooke/axe/axe`) for
  any screen that needs a tap. Without it, only screens that open from a URL or launch
  arguments can be shot.

Both need Node, which the script uses to write the run. On Linux, ImageMagick makes the
thumbnails the viewer zooms out with (macOS has `sips` built in); without it the
viewer uses the full shots.

## The script

The script is how the catalogue is rerun without the agent. Commit it. The top holds
the app's details and one small function per state; the rest is the machinery that
drives the device and writes the run, which the agent copies unchanged. On Android,
`tap` finds elements by `text`, `desc` or `id`; on iOS by `label`, `id` or `value`.

```bash
settings()  { open_link "myapp://app/settings"; }
sign_out()  { settings; tap text "Sign out"; wait_for text "Sign out?"; }

screens() {
  route /settings "Settings"
  state default default "Settings" settings
  state sign-out-dialog modal "Sign out? dialog" sign_out
}
```

```bash
bash visualice.android.sh                      # shoot every state into a new run
ONLY=/settings ONLY_DEVICE=phone bash visualice.android.sh   # one screen, not a run
visualice serve --site=<site> --open           # view it
```

After code changes, build and run the script again: each run sits next to the earlier
ones, and the viewer's version picker switches between them. A rerun shoots everything
again; it doesn't make a change catalogue the way `visualice update` does for a site.

## What it does to the device

**Android.** Each screen starts with the app's data cleared, so it opens like a fresh
install (`KEEP_DATA=1` keeps a signed-in session). One emulator stands in for every
device size: the script changes the screen size and density for each, turns off
animations, sets a clean status bar and switches to gesture navigation. It puts all of
that back when it ends, even when it fails. On a personal phone the agent asks before
clearing data.

**iOS.** The script shoots on simulators of its own ("visualice phone (iPhone 17 Pro)",
"visualice tablet (iPad Pro 13-inch (M5))"), created the first time and kept for the
next run, so your own simulators are never touched. Each screen starts from a fresh
install with the keychain reset. The simulators are shut down when the script ends.

## Limits

- A screen needs a way in from a cold start. When one has none, the agent says so and
  can suggest a debug-only deep link, but changes the app's code only with your yes.
- Taps find elements by their accessibility label, identifier or text. UIs drawn on a
  canvas (games, Unity, Flutter without semantics) can be opened by deep link but not
  tapped by label.
- iOS universal links often don't verify on a Simulator; the custom URL scheme works.
- Flutter's Simulator builds are debug builds, so the DEBUG banner shows unless the app
  turns it off.
- On an Android tablet the launcher's taskbar stays along the bottom of the shots, and
  an iPad's status bar shows today's date.
- Native desktop apps (macOS, Windows, Linux) aren't supported yet.
