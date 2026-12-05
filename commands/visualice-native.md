---
description: Catalogue every screen of the native Android or iOS app in this project — find its screens in the source, shoot each on phone and tablet sizes, and view them on the canvas
argument-hint: [screens or focus]
---

Catalogue the native app in the current project with visualice. `$ARGUMENTS`, when
given, names the screens or the focus to start with (for example "settings and
checkout", or "signed-in screens").

1. Load the `visualice-native` skill and follow it: preflight, build, find the screens
   in the source, show the user the plan and shot count, write `visualice.android.sh`
   or `visualice.ios.sh`, probe and look at every screen, then shoot and open the
   viewer.
2. If `visualice.android.sh` or `visualice.ios.sh` already exists, this is a later
   run: build, run it, look at the shots, and add any screens `$ARGUMENTS` asks for
   (skill §3–§5).
3. If the project isn't a native Android or iOS app (a website, an Electron or WebView
   app, a desktop app, or an app with no source here), say so, and point to
   `/visualice` for a site or a WebView app.
