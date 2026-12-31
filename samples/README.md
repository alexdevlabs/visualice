# Samples

One small sample for each kind of target visualice catalogues. Four of them are one app,
Third Pour, a brew journal built as a website, an Android app, an iOS app and a Mac app.
Each platform's page in the docs says how to try its sample.

| Folder                               | Platform                                                     | Live catalogue                                                   |
| ------------------------------------ | ------------------------------------------------------------ | ---------------------------------------------------------------- |
| [`web`](web)                         | [Websites](../docs/platforms/websites.md)                    | [Open it](https://alexdevlabs.github.io/visualice/demo/)         |
| [`electron`](electron)               | [Electron desktop apps](../docs/platforms/electron.md)       |                                                                  |
| [`android-webview`](android-webview) | [Android WebView apps](../docs/platforms/android-webview.md) |                                                                  |
| [`android`](android)                 | [Android apps](../docs/platforms/android.md)                 | [Open it](https://alexdevlabs.github.io/visualice/demo-android/) |
| [`ios`](ios)                         | [iOS apps](../docs/platforms/ios.md)                         | [Open it](https://alexdevlabs.github.io/visualice/demo-ios/)     |
| [`macos`](macos)                     | [macOS apps](../docs/platforms/macos.md)                     | [Open it](https://alexdevlabs.github.io/visualice/demo-macos/)   |

Each sample is a folder of its own: its own build, its own script where it has one,
nothing installed from the repo root. They are also what the tests run against, so a
change to one shows up in CI.

## The screens in the phone apps

| Screen   | States                                     |
| -------- | ------------------------------------------ |
| Sign in  | default, the errors when it's sent empty   |
| Brews    | default, the sort menu, the New brew sheet |
| A brew   | default, the More menu, the delete alert   |
| Saved    | the empty state                            |
| Profile  | default, the error for an empty name       |
| Settings | default, the sign-out alert                |
| About    | default (no link reaches it: it's tapped)  |

## The screens in the Mac app

The Mac app is laid out as a Mac app: a sidebar, a list of brews and the brew you picked,
with menu bar commands, a Brew Timer window and Settings.

| Screen     | States                                                                                                                 |
| ---------- | ---------------------------------------------------------------------------------------------------------------------- |
| Journal    | default, the sort menu, a brew's context menu, the delete dialog, no search results, the New Brew sheet and its errors |
| A brew     | default, the More menu                                                                                                 |
| Favorites  | default                                                                                                                |
| Beans      | the shelf of bags                                                                                                      |
| A bean     | its brews                                                                                                              |
| Insights   | the charts                                                                                                             |
| Brew Timer | its own window                                                                                                         |
| Settings   | General, Brewing and Account tabs, the sign-out alert                                                                  |

## For contributors

| Sample                    | Tested by                                                                                |
| ------------------------- | ---------------------------------------------------------------------------------------- |
| `web`                     | the integration tests and the docs site's demo; ships in the npm package                 |
| `electron`                | `tests/integration/app-electron.test.ts`                                                 |
| `android-webview`         | `tests/integration/app-android.test.ts` (in CI, on an emulator)                          |
| `android`, `ios`, `macos` | `tests/native-template.test.ts` checks each script against its template; runs are manual |

In this repo the blog's source is [`web/src`](web/src); `npm run fixture:build` turns it
into [`web/site`](web/site). CI fails when the committed site differs from a fresh build.

Runs land in each folder's own `.visualice/`, which git ignores. The docs site's
catalogues are exported from runs like these, zipped onto the `demos` release with
`npm run demos:pack` and `npm run demos:upload` (see [CONTRIBUTING](../CONTRIBUTING.md#the-docs-site)).
