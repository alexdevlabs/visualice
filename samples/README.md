# Samples

One small project per kind of target visualice catalogues. Each folder stands on its
own: its own build, its own script where it has one, nothing installed from the repo
root. They are also what the tests run against, so a change here shows up in CI.

| Sample                             | What it is                                                                                    | Build                                                             | Catalogue it                                                                                        | Tested by                                                                               |
| ---------------------------------- | --------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| [web](web)                         | "Third Pour", a coffee site: articles, a contact form, a login, a dashboard, modals           | `npm run fixture:build` (from `web/src` into `web/site`)          | `npm run fixture` serves it; `npm run demo:crawl` crawls it                                         | the integration tests, the docs demo; ships in the npm package                          |
| [electron](electron)               | A one-window Electron app with hash routes and a dialog                                       | none                                                              | an `app.electron` target                                                                            | `tests/integration/app-electron.test.ts`                                                |
| [android-webview](android-webview) | An Android app that is one WebView, debuggable so Playwright can attach                       | `bash build.sh` (Android SDK, JDK 17); `fixture.apk` is committed | an `app.android` target                                                                             | `tests/integration/app-android.test.ts` (CI, on an emulator)                            |
| [android](android)                 | A native Android app (Java views): Home, Settings with a dialog, Profile with an error, About | `bash build.sh` (Android SDK, JDK 17); `fixture.apk` is committed | `bash visualice.android.sh` from this folder, with an emulator or device attached                   | `tests/native-template.test.ts` checks its script against the template; runs are manual |
| [ios](ios)                         | The same app in SwiftUI                                                                       | `bash build.sh` (Xcode); `build/` is gitignored                   | `bash visualice.ios.sh` from this folder (macOS, Xcode, [AXe](https://github.com/cameroncooke/AXe)) | `tests/native-template.test.ts` checks its script against the template; runs are manual |

Runs land in the folder's own `.visualice/`, which git ignores. View one with
`npx visualice serve --site=<site>` from the same folder.

`web/site` is generated: edit `web/src` and rebuild. CI fails when the committed site
differs from a fresh build.
