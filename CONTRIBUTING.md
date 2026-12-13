# Contributing

Thanks for helping. Bugs and ideas go in [issues](https://github.com/alexdevlabs/visualice/issues);
security problems go through [`SECURITY.md`](SECURITY.md) instead. For a change bigger than
a fix, open an issue first so we can agree on the shape.

## Setup

Node 22.18 or newer, then:

```bash
npm install
npx playwright install chromium
npm run demo:crawl        # full discover → capture run against the bundled fixture site
npm run serve -- --open   # look at it
```

Run the CLI from source with `npm run vc -- <command>`.

## Checks

```bash
npm run check             # typecheck + lint + format check + unit tests
npm run test:integration  # browser-driven suites (needs playwright chromium)
npm run test:all          # both
npm run build             # dist/ (node bundle + .d.ts) and viewer/dist
npm run fixture -- --open # browse the bundled fixture site
npm run fixture:build     # rebuild samples/web/site from samples/web/src
```

`npm run check` must pass before a pull request; CI runs it plus the integration suite.
After a change to the config schema in `src/shared/config.ts`, run `npm run schema`: a unit
test fails if `config.schema.json` drifts from it.

Both the viewer and the fixture site are styled with Tailwind v4, configured in CSS rather
than a `tailwind.config.js`: the viewer's theme tokens live in `viewer/src/index.css`, the
fixture's in `samples/web/src/tailwind.input.css`.

## Tests

The unit tests are pure and fast. The browser-driven tests in `tests/integration/`
cover the end-to-end crawl against the fixture, robots enforcement, nested state discovery,
the routes-file steering loop (edit → rerun respects it), the determinism guarantee
(identical pixels across two runs of a deliberately volatile page), the packaged `cli/`
entry point run from an unrelated cwd, hover states not leaking between shots that share a
page, `screenshot.maxHeight` clamping, `--resume`, component shots and accessibility
checks, and the viewer itself — built from source and driven in a browser, from `serve` and
from a static export.

CI runs the checks on Linux and Windows, on Node 22.18 and 24. Windows is the point of the
matrix, since symlink creation and the `open`-based browser shim behave differently there. Pushing a `v*` tag runs
`release.yml`, which verifies the tag matches `package.json`, reruns everything and publishes
to npm (`prepack` builds the tarball).

## The docs site

The site at https://alexdevlabs.github.io/visualice/ is the repo's own Markdown (`docs/`,
`skills/visualice/references/`, this file and the changelog) plus `site/` for the home
and getting-started pages. `site/.vitepress/config.mts` maps each file to its page; a new
doc needs a line there and in the sidebar.

```bash
npm run site          # build it all, then serve it at http://localhost:4173/visualice/
npm run site:dev      # the docs only, with hot reload
```

The build also makes the live demos: the fixture blog's catalogue at `/demo/` (with the
blog itself copied to `/demo-site/`), and the Android, iOS and Mac samples' at
`/demo-android/`, `/demo-ios/` and `/demo-macos/`. Each is a run, exported with the
current viewer. Pages can't shoot the apps, so the four runs are kept as `site.zip`,
`android.zip`, `ios.zip` and `macos.zip` on the
[`demos` release](https://github.com/alexdevlabs/visualice/releases/tag/demos), and
`.github/workflows/pages.yml` downloads them before it builds and deploys, on every push
to `main`. To update a demo, re-shoot its sample (the native ones with their scripts),
then:

```bash
npm run demos:pack     # zip the blog (crawled fresh) and the samples' latest runs
npm run demos:upload   # replace the zips on the release (needs gh, signed in)
```

Locally, a build uses the zips in `site/.vitepress/demo-zips/` when they're there, and
otherwise crawls the blog and exports each sample's latest run.

## Conventions

- Commit subjects are `feat: …`, `fix: …` or `chore: …`, in the imperative or as a noun
  phrase, with no ticket prefix.
- The viewer's shot actions in the details tray and the floating bar must match 1:1. Both
  render `viewer/src/ShotActions.tsx`; change them only there (see [`CLAUDE.md`](CLAUDE.md)).
- Update [`CHANGELOG.md`](CHANGELOG.md) for anything a user would notice.
