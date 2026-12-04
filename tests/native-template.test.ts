import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { execFileSync } from "node:child_process";
import { promises as fs } from "node:fs";
import os from "node:os";
import path from "node:path";
import { parseViewerData } from "../viewer/src/load";
import type { Manifest } from "../src/shared/types";

// The orchestrator is imported only for `toViewerData`: nothing here may start a browser.
vi.mock("playwright", () => ({
  chromium: {
    launch: () => {
      throw new Error("unit tests must not launch a browser");
    },
  },
}));
const { toViewerData } = await import("../src/crawl/orchestrator");

/**
 * The visualice-native skill has the agent copy a shell script that shoots an Android
 * app and writes the run itself, with no visualice code involved. These tests hold that
 * script to the run format the viewer reads, so a change on either side shows up here
 * instead of as a blank canvas on someone's machine. The emulator run is manual
 * (tests/fixture-android-native).
 */

const ROOT = path.resolve(import.meta.dirname, "..");
const TEMPLATE = path.join(ROOT, "skills/visualice-native/references/android-template.sh");
const FIXTURE = path.join(ROOT, "tests/fixture-android-native/visualice.native.sh");
const MACHINERY = "# ---- The machinery";

/** The node program `write_run` pipes in, between `node - <<'NODE'` and `NODE`. */
async function runWriter(): Promise<string> {
  const script = await fs.readFile(TEMPLATE, "utf8");
  const m = /node - <<'NODE'\n([\s\S]*?)\nNODE\n/.exec(script);
  if (!m) throw new Error("no NODE heredoc in the template");
  return m[1];
}

/** The 24 bytes of a PNG the writer reads: signature, IHDR length and type, size. */
function pngHeader(width: number, height: number): Buffer {
  const b = Buffer.alloc(24);
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]).copy(b, 0);
  b.writeUInt32BE(13, 8);
  b.write("IHDR", 12, "ascii");
  b.writeUInt32BE(width, 16);
  b.writeUInt32BE(height, 20);
  return b;
}

/**
 * Runs the template's `find_el` against a UI dump, with `adb_` stubbed to print it.
 * The dump's nodes are written as uiautomator writes them, entities and all.
 */
async function findEl(dump: string, attr: string, value: string): Promise<string> {
  const script = await fs.readFile(TEMPLATE, "utf8");
  const m = /^find_el\(\) \{\n[\s\S]*?\n\}\n/m.exec(script);
  if (!m) throw new Error("no find_el in the template");
  const file = path.join(dir, "dump.xml");
  await fs.writeFile(file, dump);
  const program = `fail() { echo "$*" >&2; exit 1; }\nadb_() { cat "$DUMP"; }\n${m[0]}find_el "$@"`;
  return execFileSync("bash", ["-c", program, "find_el", attr, value], {
    env: { ...process.env, DUMP: file },
    encoding: "utf8",
  }).trim();
}

/** A node line of a uiautomator dump. */
const node = (attrs: Record<string, string>, bounds: string) =>
  `<node ${Object.entries(attrs)
    .map(([k, v]) => `${k}="${v}"`)
    .join(" ")} bounds="${bounds}" />`;

let dir: string;
beforeEach(async () => {
  dir = await fs.mkdtemp(path.join(os.tmpdir(), "vc-native-"));
});
afterEach(async () => {
  await fs.rm(dir, { recursive: true, force: true });
});

describe("the native screen script", () => {
  it("parses, in the template and in the fixture's copy", () => {
    for (const file of [TEMPLATE, FIXTURE]) execFileSync("bash", ["-n", file]);
  });

  it("has the template's machinery, unchanged, in the fixture's copy", async () => {
    const tail = async (f: string) => {
      const s = await fs.readFile(f, "utf8");
      return s.slice(s.indexOf(MACHINERY));
    };
    expect(await tail(FIXTURE)).toBe(await tail(TEMPLATE));
  });

  it("writes a run the viewer opens, the way a crawl's would be", async () => {
    const shot = async (file: string, w: number, h: number, extras = false) => {
      await fs.mkdir(path.dirname(path.join(dir, file)), { recursive: true });
      await fs.writeFile(path.join(dir, file), pngHeader(w, h));
      if (extras) {
        await fs.writeFile(path.join(dir, file.replace(/\.png$/, ".thumb.jpg")), "");
        await fs.writeFile(path.join(dir, file.replace(/\.png$/, ".mid.jpg")), "");
      }
    };
    await shot("screenshots/home/default/phone.png", 1080, 2400, true);
    await shot("screenshots/home/default/tablet.png", 1600, 2560);
    await shot("screenshots/settings/sign-out-dialog/phone.png", 1080, 2400);
    const rows = [
      [
        "/",
        "Home",
        "default",
        "default",
        "Home",
        "phone",
        "screenshots/home/default/phone.png",
        "",
      ],
      [
        "/",
        "Home",
        "default",
        "default",
        "Home",
        "tablet",
        "screenshots/home/default/tablet.png",
        "",
      ],
      [
        "/settings",
        "Settings",
        "default",
        "default",
        "Settings",
        "phone",
        "",
        "deep link myapp://settings did not open",
      ],
      [
        "/settings",
        "Settings",
        "sign-out-dialog",
        "modal",
        "Sign out? dialog",
        "phone",
        "screenshots/settings/sign-out-dialog/phone.png",
        "",
      ],
    ];
    await fs.writeFile(path.join(dir, "shots.tsv"), rows.map((r) => r.join("\t") + "\n").join(""));

    execFileSync("node", ["-"], {
      input: await runWriter(),
      env: {
        ...process.env,
        OUT: dir,
        RUN_ID: "2026-12-02T09-26-54-000Z",
        PKG: "com.example.app",
        SITE: "com.example.app",
        TITLE: "Example",
        DEVICES_SPEC: "phone 1080 2400 420\ntablet 1600 2560 320\n",
        ONLY_DEVICE: "",
      },
      stdio: ["pipe", "pipe", "pipe"],
    });

    const manifest = JSON.parse(
      await fs.readFile(path.join(dir, "crawl-map.json"), "utf8"),
    ) as Manifest;
    const written = JSON.parse(await fs.readFile(path.join(dir, "viewer-data.json"), "utf8"));

    // What the engine would make of the same crawl map is what the script wrote.
    expect(written).toEqual(JSON.parse(JSON.stringify(toViewerData(manifest))));

    const data = parseViewerData(written);
    expect(data.devices).toEqual([
      { name: "phone", width: 411, height: 914, dpr: 2.625, mobile: true },
      { name: "tablet", width: 800, height: 1280, dpr: 2, mobile: true },
    ]);
    expect(data.groups.map((g) => g.path)).toEqual(["home", "settings"]);
    expect(data.failed).toBe(1);
    const home = data.tiles.find((t) => t.id === "home__default__phone")!;
    expect(home).toMatchObject({
      full: "screenshots/home/default/phone.png",
      thumb: "screenshots/home/default/phone.thumb.jpg",
      mid: "screenshots/home/default/phone.mid.jpg",
      width: 1080,
      height: 2400,
      stateKind: "default",
    });
    expect(data.tiles.find((t) => t.id === "home__default__tablet")!.thumb).toBeUndefined();
    expect(data.tiles.find((t) => t.id === "settings__default__phone")!.error).toBe(
      "deep link myapp://settings did not open",
    );

    expect(manifest.site).toMatchObject({
      baseUrl: "android-app://com.example.app",
      runId: "2026-12-02T09-26-54-000Z",
    });
    expect(manifest.stats).toMatchObject({
      routes: 2,
      states: 3,
      shots: 3,
      failed: 1,
      complete: false,
    });
  });
});

describe("finding what to tap", () => {
  // A Flutter screen: labels merge into one content-desc, a heading shares its label
  // with a nav item, and the text fields carry no label at all.
  const dump = [
    '<?xml version="1.0" encoding="UTF-8"?><hierarchy rotation="0">',
    node(
      { text: "", class: "android.view.View", "content-desc": "Books", clickable: "false" },
      "[42,165][203,238]",
    ),
    node(
      { text: "", class: "android.widget.EditText", "content-desc": "", clickable: "true" },
      "[32,932][1049,1079]",
    ),
    node(
      { text: "", class: "android.widget.EditText", "content-desc": "", clickable: "true" },
      "[32,1079][1049,1226]",
    ),
    node(
      {
        text: "",
        class: "android.widget.Button",
        "content-desc": "Kindred&#10;Octavia E. Butler",
        clickable: "true",
      },
      "[0,658][1080,847]",
    ),
    node(
      {
        text: "Don&apos;t save",
        class: "android.widget.Button",
        "content-desc": "",
        clickable: "true",
      },
      "[10,10][20,20]",
    ),
    node(
      {
        text: "Q&amp;A",
        "resource-id": "com.example.app:id/faq",
        class: "android.widget.TextView",
        clickable: "false",
      },
      "[30,30][40,40]",
    ),
    node(
      {
        text: "",
        class: "android.widget.Button",
        "content-desc": "Books&#10;Tab 1 of 3",
        clickable: "true",
      },
      "[0,2122][360,2274]",
    ),
    "</hierarchy>",
  ].join("");

  it("prefers a clickable match to an earlier one that isn't", async () => {
    expect(await findEl(dump, "desc", "books")).toBe("0 2122 360 2274");
  });

  it("matches one line of a merged label, but not part of a line", async () => {
    expect(await findEl(dump, "desc", "Kindred")).toBe("0 658 1080 847");
    expect(await findEl(dump, "desc", "Octavia E. Butler")).toBe("0 658 1080 847");
    expect(await findEl(dump, "desc", "Tab")).toBe("");
  });

  it("decodes the dump's XML entities", async () => {
    expect(await findEl(dump, "text", "Don't save")).toBe("10 10 20 20");
    expect(await findEl(dump, "text", "Q&A")).toBe("30 30 40 40");
  });

  it("falls back to the first match when none is clickable", async () => {
    expect(await findEl(dump, "id", "faq")).toBe("30 30 40 40");
    expect(await findEl(dump, "id", "com.example.app:id/faq")).toBe("30 30 40 40");
  });

  it("finds the nth text field, for fields with no label", async () => {
    expect(await findEl(dump, "field", "2")).toBe("32 1079 1049 1226");
    expect(await findEl(dump, "field", "3")).toBe("");
  });
});
