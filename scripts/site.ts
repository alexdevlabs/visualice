/**
 * The docs site and its live demos, as GitHub Pages serves them.
 *
 *   npm run site           build everything, then serve it at http://localhost:4173/visualice/
 *   npm run site:dev       the docs only, with hot reload (the demos aren't built in dev)
 *   npm run site:build     build into site/.vitepress/dist (what .github/workflows/pages.yml deploys)
 *   npm run site:preview   serve an existing build
 *   npm run demos:pack     zip each demo's run into site/.vitepress/demo-zips/
 *   npm run demos:upload   attach those zips to the `demos` GitHub release
 *
 * Four demos, each a catalogue of one "Third Pour" sample exported with `visualice
 * export`: the blog (samples/web/site) at /demo/, the Android app at /demo-android/,
 * the iOS app at /demo-ios/ and the Mac app at /demo-macos/. The blog itself is also copied to /demo-site/, so the
 * viewer's "Live page" links lead somewhere real.
 *
 * Pages can't shoot them (the apps need an emulator, a simulator and a Mac), so each
 * demo's run is zipped once (site.zip, android.zip, ios.zip, macos.zip) and kept on the `demos` release.
 * The Pages build downloads the zips and only exports them, so the shots stay as they
 * were taken while the viewer around them is always the current one. To update them,
 * re-shoot the samples, then `npm run demos:pack && npm run demos:upload`.
 *
 * Without a zip, a local build falls back to a fresh crawl of the blog and each native
 * sample's latest run in its own .visualice/ (a sample with neither is skipped).
 */
import path from "node:path";
import { promises as fs, existsSync } from "node:fs";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import { serveDirectory } from "../src/shared/static-server";
import { nodeBinCommand } from "../src/shared/node-bin";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const SITE = path.join(ROOT, "site");
const DIST = path.join(SITE, ".vitepress", "dist");
const PUBLIC = path.join(SITE, "public");
const WORK = path.join(SITE, ".vitepress", ".demo");
const FIXTURE = path.join(ROOT, "samples", "web", "site");

/** Where Pages serves the site. Must match `base` in site/.vitepress/config.mts. */
const BASE = "/visualice/";
const ORIGIN = "https://alexdevlabs.github.io";
const DEMO_SITE = "third-pour";

/** Where the demo zips are kept: a release of this repo, apart from the npm ones (v*). */
const REPO = "alexdevlabs/visualice";
const RELEASE = "demos";
const ZIPS = path.join(SITE, ".vitepress", "demo-zips");

/** The demos: the zip each one's run is kept in, the site it was shot as, where it's served. */
interface Demo {
  name: "site" | "android" | "ios" | "macos";
  site: string;
  out: string;
}
const DEMOS: Demo[] = [
  { name: "site", site: DEMO_SITE, out: "demo" },
  { name: "android", site: "com.visualice.thirdpour", out: "demo-android" },
  { name: "ios", site: "com.visualice.thirdpour-ios", out: "demo-ios" },
  { name: "macos", site: "com.visualice.thirdpour-macos", out: "demo-macos" },
];

function run(pkg: string, args: string[], cwd = ROOT): Promise<void> {
  const cmd = nodeBinCommand(pkg, args, ROOT);
  if (!cmd) throw new Error(`${pkg} isn't installed: run npm install`);
  return new Promise((resolve, reject) => {
    const child = spawn(cmd[0], cmd[1], { cwd, stdio: "inherit" });
    child.on("error", reject);
    child.on("exit", (code) =>
      code === 0 ? resolve() : reject(new Error(`${pkg} ${args[0]} exited with ${code}`)),
    );
  });
}

/** A command off the PATH (zip, unzip, gh). */
function exec(cmd: string, args: string[], cwd = ROOT): Promise<void> {
  return new Promise((resolve, reject) => {
    const child = spawn(cmd, args, { cwd, stdio: "inherit" });
    child.on("error", reject);
    child.on("exit", (code) =>
      code === 0 ? resolve() : reject(new Error(`${cmd} ${args[0]} exited with ${code}`)),
    );
  });
}

/** The visualice CLI, from source. */
const visualice = (args: string[], cwd: string) =>
  run("tsx", [path.join(ROOT, "src", "cli.ts"), ...args], cwd);

/** Images the pages use, from the repo's assets (site/public/ is gitignored). */
async function prepare(): Promise<void> {
  await fs.mkdir(PUBLIC, { recursive: true });
  const copies: [string, string][] = [
    ["assets/logo/visualice-app-icon.svg", "mark.svg"],
    ["assets/logo/visualice-favicon.svg", "favicon.svg"],
    ["assets/viewer.webp", "viewer.webp"],
    ["assets/viewer-zoom.webp", "viewer-zoom.webp"],
    ["assets/og.png", "og.png"],
  ];
  for (const [from, to] of copies) await fs.copyFile(path.join(ROOT, from), path.join(PUBLIC, to));
}

/** A run to export: the output folder it's under and, unless it's the latest, its id. */
interface RunRef {
  dir: string;
  run?: string;
  from: string;
}

/** Crawl the blog fresh, at the root of a local server so routes read /about, not
 *  /visualice/demo-site/about. */
async function crawlBlog(): Promise<RunRef> {
  const dir = path.join(WORK, "out");
  const server = await serveDirectory(FIXTURE);
  try {
    console.log(`\n› crawling the demo site (${server.url})…`);
    await visualice(
      ["crawl", server.url, `--dir=${dir}`, `--site=${DEMO_SITE}`, "--no-save", "--quiet"],
      WORK,
    );
  } finally {
    await server.close();
  }
  return { dir, from: "a fresh crawl" };
}

/** The demo's run on this machine: a fresh crawl of the blog, or a native sample's latest. */
async function localRun(demo: Demo): Promise<RunRef | undefined> {
  if (demo.name === "site") return crawlBlog();
  const dir = path.join(ROOT, "samples", demo.name, ".visualice");
  if (!existsSync(path.join(dir, "sites", demo.site, "runs", "latest"))) return undefined;
  return { dir, from: `samples/${demo.name}` };
}

/** The demo's zip, unpacked into an output folder of its own. */
async function unzipRun(demo: Demo, zip: string): Promise<RunRef> {
  const dir = path.join(WORK, "zips", demo.name);
  const tmp = path.join(dir, "unzipped");
  await fs.mkdir(tmp, { recursive: true });
  await exec("unzip", ["-q", zip, "-d", tmp]);
  const data = JSON.parse(await fs.readFile(path.join(tmp, "viewer-data.json"), "utf8")) as {
    site: { runId: string };
  };
  const run = data.site.runId;
  const runs = path.join(dir, "sites", demo.site, "runs");
  await fs.mkdir(runs, { recursive: true });
  await fs.rename(tmp, path.join(runs, run));
  return { dir, run, from: path.relative(ROOT, zip) };
}

/** Where a demo's run comes from: its zip when there is one, else this machine. */
async function demoRun(demo: Demo): Promise<RunRef | undefined> {
  const zip = path.join(ZIPS, `${demo.name}.zip`);
  if (existsSync(zip)) return unzipRun(demo, zip);
  // Pages can't crawl or shoot: there, a missing zip is a missing download.
  if (process.env.CI) {
    throw new Error(`no ${path.relative(ROOT, zip)}: download the '${RELEASE}' release first`);
  }
  return localRun(demo);
}

/** Point the fixture's root-absolute URLs (`href="/about"`) at where it's hosted. */
function rebase(html: string, base: string): string {
  return html
    .replace(/(href|src)="\/(?!\/)/g, `$1="${base}`)
    .replace(/location\.href = '\//g, `location.href = '${base}`);
}

async function copyFixture(dest: string, base: string): Promise<void> {
  const files = await fs.readdir(FIXTURE, { recursive: true, withFileTypes: true });
  for (const f of files) {
    if (!f.isFile() || f.name === "crawl-map.input.json") continue;
    const from = path.join(f.parentPath, f.name);
    const to = path.join(dest, path.relative(FIXTURE, from));
    await fs.mkdir(path.dirname(to), { recursive: true });
    if (!f.name.endsWith(".html")) {
      await fs.copyFile(from, to);
      continue;
    }
    const html = rebase(await fs.readFile(from, "utf8"), base);
    await fs.writeFile(to, html);
    // `articles.html` beside an `articles/` folder: Pages may answer /articles by
    // redirecting into the folder, so the page is its index.html too.
    const folder = from.slice(0, -".html".length);
    if (existsSync(folder)) {
      const index = path.join(to.slice(0, -".html".length), "index.html");
      await fs.mkdir(path.dirname(index), { recursive: true });
      await fs.writeFile(index, html);
    }
  }
}

async function buildDemos(): Promise<void> {
  // Always fresh, as in CI: an old build on disk would put a stale viewer in the demos.
  await run("vite", ["build", "viewer"]);
  await fs.rm(WORK, { recursive: true, force: true });
  await fs.mkdir(WORK, { recursive: true });

  for (const demo of DEMOS) {
    const ref = await demoRun(demo);
    if (!ref) {
      console.log(
        `! no ${demo.name} run (no zip, nothing in samples/${demo.name}): /${demo.out}/ skipped`,
      );
      continue;
    }
    const dest = path.join(DIST, demo.out);
    const args = ["export", dest, `--dir=${ref.dir}`, `--site=${demo.site}`, "--quiet"];
    await visualice(ref.run ? [...args, `--run=${ref.run}`] : args, WORK);
    if (demo.name === "site") await hostBlog(dest);
    console.log(`✓ ${demo.out}: exported from ${ref.from}`);
  }
}

/** "Live page" in the blog's demo goes to the hosted copy of the blog, not the local
 *  server it was crawled from: liveBase is where the viewer resolves routes when set. */
async function hostBlog(demo: string): Promise<void> {
  const dataFile = path.join(demo, "data", "viewer-data.json");
  const data = JSON.parse(await fs.readFile(dataFile, "utf8")) as {
    site: { origin: string; liveBase?: string };
  };
  const hosted = `${BASE}demo-site`;
  data.site.liveBase = `${ORIGIN}${hosted}`;
  data.site.origin = `${ORIGIN}${hosted}`;
  await fs.writeFile(dataFile, JSON.stringify(data));
  await copyFixture(path.join(DIST, "demo-site"), `${hosted}/`);
}

/** Zip each demo's run from this machine, for `upload`. */
async function pack(): Promise<void> {
  await fs.rm(WORK, { recursive: true, force: true });
  await fs.mkdir(WORK, { recursive: true });
  await fs.mkdir(ZIPS, { recursive: true });
  for (const demo of DEMOS) {
    const ref = await localRun(demo);
    if (!ref) {
      console.log(
        `! no ${demo.name} run in samples/${demo.name}/.visualice: ${demo.name}.zip not packed`,
      );
      continue;
    }
    const zip = path.join(ZIPS, `${demo.name}.zip`);
    await fs.rm(zip, { force: true });
    // From inside the run (through `latest`), so the zip holds its files at the top.
    const runDir = path.join(ref.dir, "sites", demo.site, "runs", "latest");
    await exec("zip", ["-rq", zip, ".", "-x", ".incomplete"], runDir);
    const { size } = await fs.stat(zip);
    console.log(`✓ ${path.relative(ROOT, zip)}: ${(size / 1e6).toFixed(1)} MB, from ${ref.from}`);
  }
}

/** Attach the packed zips to the `demos` release, replacing what's there. */
async function upload(): Promise<void> {
  const zips = DEMOS.map((d) => path.join(ZIPS, `${d.name}.zip`)).filter((z) => existsSync(z));
  if (!zips.length) throw new Error("no zips to upload: run npm run demos:pack");
  const repo = ["--repo", REPO];
  try {
    await exec("gh", ["release", "view", RELEASE, ...repo]);
  } catch {
    // Not the "latest" release, and marked a prerelease: the npm releases stay on top.
    await exec("gh", [
      "release",
      "create",
      RELEASE,
      ...repo,
      "--title",
      "Live demo data",
      "--notes",
      "The runs the docs site's live demos are exported from (scripts/site.ts). Not a visualice release.",
      "--prerelease",
      "--latest=false",
    ]);
  }
  await exec("gh", ["release", "upload", RELEASE, ...zips, "--clobber", ...repo]);
  console.log(`✓ uploaded ${zips.map((z) => path.basename(z)).join(", ")} to ${REPO}@${RELEASE}`);
}

async function build(): Promise<void> {
  await prepare();
  await run("vitepress", ["build", "site"]);
  await buildDemos();
}

/** Serve the build under BASE, with Pages' rules: `/x` → `x.html`, `/x/` → `x/index.html`. */
async function preview(port: number): Promise<void> {
  if (!existsSync(path.join(DIST, "index.html"))) {
    throw new Error("nothing built yet: run npm run site:build");
  }
  const server = await serveDirectory(DIST, { port, base: BASE, notFound: "404.html" });
  console.log(`\n  docs   ${server.url}${BASE}`);
  for (const { out } of DEMOS) {
    if (existsSync(path.join(DIST, out))) console.log(`  demo   ${server.url}${BASE}${out}/`);
  }
  console.log("");
  console.log("press Ctrl-C to stop.");
  await new Promise<void>((resolve) => process.once("SIGINT", resolve));
  await server.close();
}

const [command = "all", ...rest] = process.argv.slice(2);
const port = Number(rest.find((a) => a.startsWith("--port="))?.slice(7) ?? 4173);

try {
  if (command === "dev") {
    await prepare();
    await run("vitepress", ["dev", "site", "--port", String(port)]);
  } else if (command === "build") {
    await build();
  } else if (command === "pack") {
    await pack();
  } else if (command === "upload") {
    await upload();
  } else if (command === "preview") {
    await preview(port);
  } else if (command === "all") {
    await build();
    await preview(port);
  } else {
    throw new Error(
      `unknown command '${command}': dev, build, preview, pack, upload, or none for all`,
    );
  }
} catch (e) {
  console.error(e instanceof Error ? e.message : e);
  process.exit(1);
}
