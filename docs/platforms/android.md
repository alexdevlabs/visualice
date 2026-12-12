# Android apps

visualice can catalogue a native **Android** app: Kotlin, Java, Jetpack Compose, React
Native, Flutter, .NET MAUI, or any other stack that builds an APK. There is no crawl
command for it. An agent does the crawling, following the `visualice-native` skill: it
reads the app's source for every screen and state, writes a script that opens each one
from a cold start, and shoots them on an emulator. The shots open in the same viewer as
a website's.

It only works on **an app whose source is in the project you're working in**. An app
from a store, or one whose source you don't have, can't be catalogued. For an app whose
screens are a WebView (Capacitor, Ionic, Cordova), see
[Android WebView apps](android-webview.md): the full crawler works on those.

## Get started

In Claude Code, with the plugin installed, open the app's project and run:

```
/visualice-native
```

Or ask Claude to "screenshot every screen of this app". The agent builds a debug build,
shows you the plan and the shot count before shooting, writes the script as
`visualice.android.sh` at the project root, checks every shot, and opens the viewer.
[How native capture works](../native.md) has every step, and how to rerun the script
without the agent.

## What it needs

On macOS or Linux:

- the Android SDK's `adb`, and an emulator or a phone connected over USB;
- what the project needs to build (a JDK, Flutter, Node for React Native, …);
- Node, which the script uses to write the run;
- on Linux, ImageMagick for the thumbnails the viewer zooms out with (macOS has `sips`
  built in). Without it the viewer uses the full shots.

## What it does to the device

Each screen starts with the app's data cleared, so it opens like a fresh install
(`KEEP_DATA=1` keeps a signed-in session). One emulator stands in for every device size:
the script changes the screen size and density for each, turns off animations, sets a
clean status bar and switches to gesture navigation. It puts all of that back when it
ends, even when it fails. On a personal phone the agent asks before clearing data.

## Screen sizes

The script shoots a phone and a tablet on the same emulator, by changing its screen
size and density between them.

## Limits

- A screen needs a way in from a cold start: a deep link, an exported activity, or a
  tap path from the first screen. When one has none, the agent says so and can suggest
  a debug-only deep link, but changes the app's code only with your yes.
- Taps find elements by their text, content description or resource id. UIs drawn on a
  canvas (games, Unity, Flutter without semantics) can be opened by deep link but not
  tapped by label.
- On a tablet the launcher's taskbar stays along the bottom of the shots.

## Try it

The sample is Third Pour, a brew journal in plain Android views, with tabs, a sort menu,
a bottom sheet, dialogs, an empty state and form errors.
[Its catalogue](https://alexdevlabs.github.io/visualice/demo-android/) has seven screens
and fourteen states, shot on a phone and a tablet. Its script,
[`visualice.android.sh`](../../samples/android/visualice.android.sh), signs in by
typing and opens screens with `thirdpour://` links and by tapping tabs. With the Android
SDK and an emulator or a device attached:

```bash
cd samples/android
bash visualice.android.sh                                   # shoot every screen into a run
npx visualice serve --site=com.visualice.thirdpour --open   # open it
```

`thirdpour.apk` is committed. `bash build.sh` rebuilds it with the Android SDK and JDK 17.
