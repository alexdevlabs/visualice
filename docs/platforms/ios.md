# iOS apps

visualice can catalogue a native **iOS** app: Swift, SwiftUI, UIKit, React Native,
Flutter, .NET MAUI, or any other stack that builds a Simulator app. There is no crawl
command for it. An agent does the crawling, following the `visualice-native` skill: it
reads the app's source for every screen and state, writes a script that opens each one
from a cold start, and shoots them on iPhone and iPad simulators. The shots open in the
same viewer as a website's.

It only works on **an app whose source is in the project you're working in**. An app
from the App Store, or one whose source you don't have, can't be catalogued. Neither can
an iOS app whose screens are a WebView (Capacitor, Ionic, Cordova) yet: Playwright can't
attach to an iOS WebView, so the crawler that handles
[Android WebView apps](android-webview.md) doesn't work there.

## Get started

In Claude Code, with the plugin installed, open the app's project and run:

```
/visualice-native
```

Or ask Claude to "screenshot every screen of this app". The agent builds a debug build,
shows you the plan and the shot count before shooting, writes the script as
`visualice.ios.sh` at the project root, checks every shot, and opens the viewer.
[How native capture works](../native.md) has every step, and how to rerun the script
without the agent.

## What it needs

On macOS only:

- Xcode, with an iOS Simulator runtime;
- [AXe](https://github.com/cameroncooke/AXe) (`brew install cameroncooke/axe/axe`) for
  any screen that needs a tap. Without it, only screens that open from a URL or launch
  arguments can be shot;
- what the project needs to build (Flutter, Node for React Native, …);
- Node, which the script uses to write the run.

## What it does to the device

The script shoots on simulators of its own ("visualice phone (iPhone 17 Pro)",
"visualice tablet (iPad Pro 13-inch (M5))"), created the first time and kept for the
next run, so your own simulators are never touched. Each screen starts from a fresh
install with the keychain reset. The simulators are shut down when the script ends.

## Screen sizes

The script shoots an iPhone and an iPad, each on its own simulator.

## Limits

- A screen needs a way in from a cold start: a URL, launch arguments, or a tap path
  from the first screen. When one has none, the agent says so and can suggest a
  debug-only deep link, but changes the app's code only with your yes.
- Taps find elements by their accessibility label, identifier or value. UIs drawn on a
  canvas (games, Unity, Flutter without semantics) can be opened by deep link but not
  tapped by label.
- Universal links often don't verify on a Simulator; the custom URL scheme works.
- Flutter's Simulator builds are debug builds, so the DEBUG banner shows unless the app
  turns it off.
- An iPad's status bar shows today's date.

## Try it

The sample is Third Pour, the same brew journal as the [Android sample](android.md#try-it),
in SwiftUI, with the same seven screens and fourteen states, so
[its catalogue](https://alexdevlabs.github.io/visualice/demo-ios/) lines up with the
Android one shot for shot. Its script, [`visualice.ios.sh`](../../samples/ios/visualice.ios.sh),
drives the app on iPhone and iPad simulators it creates for itself, tapping and typing
through AXe. You need macOS, Xcode and AXe:

```bash
cd samples/ios
bash build.sh                                                   # build the app (build/ is gitignored)
bash visualice.ios.sh                                           # shoot every screen into a run
npx visualice serve --site=com.visualice.thirdpour-ios --open   # open it
```
