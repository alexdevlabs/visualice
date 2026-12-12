# Android WebView apps

visualice can catalogue an **Android app whose screens are a WebView**: Capacitor,
Ionic, Cordova, or a WebView of your own. Those screens are web pages inside, so
discovery, recipes, write blocking, probes and the viewer work the way they do for a
[website](websites.md). This is experimental: it rests on Playwright's Android support,
which Playwright itself marks experimental.

The native parts of a hybrid app, and apps written in Kotlin, Java, Compose, React
Native or Flutter, have no web page to crawl: see [Android apps](android.md). A WebView
app on iOS can't be crawled this way, because Playwright can't attach to an iOS WebView;
see [iOS apps](ios.md).

## Get started

Point `app.android` at the app instead of setting a `target`:

```json
{
  "app": {
    "android": {
      "package": "com.example.app",
      "apk": "android/app/build/outputs/apk/debug/app-debug.apk"
    }
  }
}
```

Then crawl as usual, with no URL:

```bash
visualice crawl
```

With an agent, write the config first (`visualice init` takes a URL), then ask it to run
visualice: the skill reads `app` from the config.

`apk` is installed before the crawl; leave it out for an app that's already on the
device. Each launch stops the app, clears its data and starts it again, so every
shot starts like a fresh install. Set `clearData: false` to keep a session you signed
in to on the device.

| Option           | What it does                                                                                                 |
| ---------------- | ------------------------------------------------------------------------------------------------------------ |
| `package`        | The app's package name. Required.                                                                            |
| `activity`       | The activity to start (`.MainActivity`). Default: the app's launcher activity.                               |
| `apk`            | An APK to install first.                                                                                     |
| `device`         | The adb serial to use.                                                                                       |
| `clearData`      | Clear the app's data before every launch (default `true`).                                                   |
| `frame`          | `webview` (default): shots show the WebView's page. `screen`: the whole screen, status bar and native parts. |
| `startTimeoutMs` | How long to wait for the WebView after starting the app (default 30000).                                     |

## What it needs

- **adb**, from the Android SDK platform tools;
- **an emulator or a phone**: a running emulator, or a phone with USB debugging on. The
  first device adb lists is used, or the one `device` names (`emulator-5554`);
- **a debuggable WebView**: a debug build, or an app that calls
  `WebView.setWebContentsDebuggingEnabled(true)`. Release builds from a store mostly
  can't be crawled. visualice says so when it finds the app running without one.

## Screen sizes

An Android app gets one device when the config names none: `phone`, 412×915 at pixel
ratio 2.625. Each device in `devices` sets the emulator's screen with `wm size` and
`wm density`, so one emulator stands in for a phone and a tablet alike. The screen
is put back when the crawl ends. With `frame: "webview"` a shot is the WebView,
which is the screen minus the app's own bars.

## What's different from a website

- **Pages are named from the app's folder.** An app loads its pages from disk, so a
  page's route is its path from the folder the first page is in: `/index.html`,
  `/index.html#/settings`. Hash routes are found from links, the way they are on a site.
- **One copy at a time.** `politeness.concurrency` is 1, and a state marked `isolate`
  gets a fresh copy of the app.
- **No mobile pass, robots.txt or sitemap.** States are found at the size they're
  captured at.
- **Writes to any host count.** An app has no web host of its own, so while
  `discovery.interactions.apiHosts` is empty, a write to any host blocks the trigger
  and leaves it out. List the app's backend there to count only its writes.
- **No login recipes.** An app keeps its session in its own data. Sign in once on the
  device and keep that session with `app.android.clearData: false`.
- **Run folder.** Runs go under `.visualice/sites/<app name>/`. Set `app.name` or
  `output.site` to choose the name.

## Try it

[`samples/android-webview`](../../samples/android-webview) is an Android app that is one
WebView, debuggable so Playwright can attach, the one the integration tests crawl in CI.
`fixture.apk` is committed (`bash build.sh` rebuilds it). There's no live catalogue of
it. In a checkout of this repo, with an emulator running, put this in
`visualice.config.json` at the repo root and run `npm run crawl`:

```json
{
  "app": {
    "android": { "package": "com.visualice.fixture", "apk": "samples/android-webview/fixture.apk" }
  }
}
```
