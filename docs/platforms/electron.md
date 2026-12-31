# Electron desktop apps

visualice can catalogue a desktop app built with **Electron**: VS Code, Slack, Discord, or
one you're building. Its windows are web pages inside, so discovery, recipes, write
blocking, probes and the viewer work the way they do for a [website](websites.md). This
is experimental: it rests on Playwright's Electron support, which Playwright itself marks
experimental.

A native Mac app (SwiftUI, AppKit, …) in your own project is catalogued by an agent
instead: see [macOS apps](macos.md). Native Windows and Linux desktop apps aren't
supported yet.

## Get started

Point `app.electron.executable` at the app instead of setting a `target`:

```json
{
  "app": {
    "electron": { "executable": "/Applications/Visual Studio Code.app" }
  }
}
```

`executable` can be:

- a macOS `.app` bundle: the program its Info.plist names is run;
- the app's program itself (`C:\Program Files\Foo\Foo.exe`, `/opt/foo/foo`);
- the folder of an Electron project you are building: a package.json with a `main`, and
  `electron` installed in it (`npm i -D electron`).

Then crawl as usual, with no URL:

```bash
visualice crawl
```

With an agent, write the config first (`visualice init` takes a URL), then ask it to run
visualice: the skill reads `app` from the config.

Each shot starts a fresh copy of the app with an empty profile in a temporary folder,
which is deleted afterwards. The crawl never touches your own profile, so you won't
find yourself signed out, and there's nothing to clean up. The app's windows open on
screen while it runs.

| Option           | What it does                                                                                                              |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `args`           | Extra command-line arguments, such as `["--disable-extensions"]` for VS Code.                                             |
| `env`            | Extra environment variables; `${ENV_VAR}` placeholders resolve.                                                           |
| `profile`        | A user-data folder to start every launch from, such as one already signed in. It's copied for each launch, never changed. |
| `connect`        | `auto` (default), `launch` or `cdp`: see below.                                                                           |
| `startTimeoutMs` | How long to wait for the first window (default 30000).                                                                    |

## What it needs

- Node 22.18 or newer, on macOS, Windows or Linux.
- The app, installed or built. A store build works when it leaves its inspector or its
  remote debugging port on (below).

### Apps that switch off the inspector

Playwright starts an Electron app with its Node inspector, and an app can switch that
off when it's built (Slack and Discord do). visualice reads this from the app's binary
before starting it. If the inspector is off, it starts the app with Chromium's remote
debugging port instead and connects over CDP, and says so in the log. That's what
`connect: "auto"` does; `launch` and `cdp` force one or the other. An app that also
strips the remote debugging port can't be crawled.

While an app is connected over CDP, its debugging port is open on `127.0.0.1` for as
long as that copy runs, and any program on your computer could connect to it and
control the app. visualice has the app pick a free port itself and connects to the
endpoint the app writes into its private profile folder, but it can't close the port
to other local programs. Keep that in mind before crawling over CDP with a signed-in
`profile` on a shared machine.

## Screen sizes

An Electron app gets one device when the config names none: `desktop`, 1280×800 at
pixel ratio 2. Each device in `devices` is a window size. The pixel ratio is forced
with `--force-device-scale-factor`, so shots come out the same on any screen. `mobile`,
`touch`, `userAgent` and `browser` don't apply to an app. An app with a minimum window
size won't go smaller than it, and the log says when a window didn't reach the size
asked for.

## What's different from a website

- **Pages are named from the app's folder.** An app loads its pages from disk, so a
  page's route is its path from the folder the first page is in: `/index.html`,
  `/index.html#/settings`. Hash routes are found from links, the way they are on a site.
  An app that is one page with no routes, like VS Code, has one route. Its screens are
  found by clicking, as states.
- **One copy at a time.** `politeness.concurrency` is 1, and a state marked `isolate`
  gets a fresh copy of the app.
- **No mobile pass, robots.txt or sitemap.** States are found at the size they're
  captured at.
- **Writes to any host count.** An app has no web host of its own, so while
  `discovery.interactions.apiHosts` is empty, a write to any host blocks the trigger
  and leaves it out. List the app's backend there to count only its writes.
- **No login recipes.** An app keeps its session in its own profile. Sign in once and
  start from that session with `app.electron.profile`.
- **Run folder.** Runs go under `.visualice/sites/<app name>/`. Set `app.name` or
  `output.site` to choose the name.

## Try it

[`samples/electron`](../../samples/electron) is a one-window Electron app with hash
routes and a dialog, the one the integration tests crawl. There's no live catalogue of
it. In a checkout of this repo, after `npm install` (Electron is one of its dev
dependencies), put this in `visualice.config.json` at the repo root and run
`npm run crawl`:

```json
{ "app": { "electron": { "executable": "samples/electron" } } }
```
