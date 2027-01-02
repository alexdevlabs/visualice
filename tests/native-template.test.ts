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
 * The visualice-native skill has the agent copy a shell script that shoots an Android,
 * iOS or macOS app and writes the run itself, with no visualice code involved. These
 * tests hold those scripts to the run format the viewer reads, so a change on either
 * side shows up here instead of as a blank canvas on someone's machine. The emulator,
 * simulator and Mac runs are manual (samples/android, samples/ios, samples/macos).
 */

const ROOT = path.resolve(import.meta.dirname, "..");
const TEMPLATE = path.join(ROOT, "skills/visualice-native/references/android-template.sh");
const FIXTURE = path.join(ROOT, "samples/android/visualice.android.sh");
const IOS_TEMPLATE = path.join(ROOT, "skills/visualice-native/references/ios-template.sh");
const IOS_FIXTURE = path.join(ROOT, "samples/ios/visualice.ios.sh");
const MAC_TEMPLATE = path.join(ROOT, "skills/visualice-native/references/macos-template.sh");
const MAC_FIXTURE = path.join(ROOT, "samples/macos/visualice.macos.sh");
const MACHINERY = "# ---- The machinery";

/** The node program `write_run` pipes in, between `node - <<'NODE'` and `NODE`. */
async function runWriter(template = TEMPLATE): Promise<string> {
  const script = await fs.readFile(template, "utf8");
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
 * Runs a template's `find_el` against a UI dump, with `adb_` (Android) or `axe_` (iOS)
 * stubbed to print it. Android dumps are written as uiautomator writes them, entities
 * and all; iOS dumps as AXe's `describe-ui` prints them.
 */
async function findEl(
  dump: string,
  attr: string,
  value: string,
  template = TEMPLATE,
  agentPages: string[] = [],
): Promise<string> {
  const script = await fs.readFile(template, "utf8");
  const m = /^find_el\(\) \{\n[\s\S]*?\n\}\n/m.exec(script);
  if (!m) throw new Error(`no find_el in ${template}`);
  // The iOS script shares its matching between AXe's two reads, and pages the agent read.
  const extras = [/^FIND_MATCH='[\s\S]*?'\n/m, /^agent_snapshot\(\) \{\n[\s\S]*?\n\}\n/m]
    .map((re) => re.exec(script)?.[0] ?? "")
    .join("");
  const file = path.join(dir, "dump");
  await fs.writeFile(file, dump);
  const pages = await Promise.all(
    [0, 1].map(async (i) => {
      const p = path.join(dir, `agent${i}`);
      await fs.writeFile(p, agentPages[i] ?? "");
      return p;
    }),
  );
  // AXe's agent read is a page of rows (the second page asked for by --row-offset 64);
  // anything else is its tree.
  const axe = `axe_() { case " $* " in *" --row-offset 64 "*) cat "$AGENT1" ;; *" --agent "*) cat "$AGENT0" ;; *) cat "$DUMP" ;; esac; }`;
  const stubs = `fail() { echo "$*" >&2; exit 1; }\nadb_() { cat "$DUMP"; }\n${axe}\n`;
  // The attribute and value go in the environment: on Windows, arguments pass through
  // its command line, which the script itself never does.
  const program = `${stubs}${extras}${m[0]}find_el "$FIND_ATTR" "$FIND_VALUE"`;
  return execFileSync("bash", ["-c", program], {
    env: {
      ...process.env,
      FIND_ATTR: attr,
      FIND_VALUE: value,
      DUMP: file,
      AGENT0: pages[0],
      AGENT1: pages[1],
    },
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
  it("parses, in the templates and in the fixtures' copies", () => {
    for (const file of [TEMPLATE, FIXTURE, IOS_TEMPLATE, IOS_FIXTURE, MAC_TEMPLATE, MAC_FIXTURE]) {
      execFileSync("bash", ["-n", file]);
    }
  });

  it("has each template's machinery, unchanged, in its fixture's copy", async () => {
    const tail = async (f: string) => {
      const s = await fs.readFile(f, "utf8");
      return s.slice(s.indexOf(MACHINERY));
    };
    expect(await tail(FIXTURE)).toBe(await tail(TEMPLATE));
    expect(await tail(IOS_FIXTURE)).toBe(await tail(IOS_TEMPLATE));
    expect(await tail(MAC_FIXTURE)).toBe(await tail(MAC_TEMPLATE));
  });

  it("writes the run the same way on Android, iOS and macOS", async () => {
    expect(await runWriter(IOS_TEMPLATE)).toBe(await runWriter(TEMPLATE));
    expect(await runWriter(MAC_TEMPLATE)).toBe(await runWriter(TEMPLATE));
  });

  it("writes a Mac app's window sizes as desktop devices", async () => {
    await fs.mkdir(path.join(dir, "screenshots/home/default"), { recursive: true });
    await fs.writeFile(path.join(dir, "screenshots/home/default/small.png"), pngHeader(2048, 1440));
    await fs.writeFile(
      path.join(dir, "shots.tsv"),
      [
        "/",
        "Home",
        "default",
        "default",
        "Home",
        "small",
        "screenshots/home/default/small.png",
        "",
      ].join("\t") + "\n",
    );
    execFileSync("node", ["-"], {
      input: await runWriter(MAC_TEMPLATE),
      env: {
        ...process.env,
        OUT: dir,
        RUN_ID: "2026-12-13T06-07-43-000Z",
        PLATFORM: "macos",
        APP_ID: "com.example.app",
        SITE: "com.example.app-macos",
        TITLE: "Example",
        // As the macOS script writes them: points × the screen's scale, at 160 × scale.
        DEVICES_SPEC: "small 2048 1440 320\nlarge 2880 1800 320\n",
        DESKTOP: "1",
        ONLY_DEVICE: "",
      },
      stdio: ["pipe", "pipe", "pipe"],
    });
    const written = JSON.parse(await fs.readFile(path.join(dir, "viewer-data.json"), "utf8"));
    expect(written.devices).toEqual([
      { name: "small", width: 1024, height: 720, dpr: 2, mobile: false, touch: false },
      { name: "large", width: 1440, height: 900, dpr: 2, mobile: false, touch: false },
    ]);
    expect(written.site).toMatchObject({
      baseUrl: "macos-app://com.example.app",
      framework: "macos",
    });
    expect(parseViewerData(written).tiles[0]).toMatchObject({
      device: "small",
      width: 2048,
      height: 1440,
    });
  });

  it("finds the macOS helper's source where the script looks for it", async () => {
    // build_helper's own extraction, run on the template.
    const script = await fs.readFile(MAC_TEMPLATE, "utf8");
    const m = /^build_helper\(\) \{\n {2}local src hash\n {2}src=\$\((.*)\)\n/m.exec(script);
    if (!m) throw new Error("no build_helper in the macOS template");
    const src = execFileSync("bash", ["-c", m[1].replace('"$0"', '"$TEMPLATE"')], {
      env: { ...process.env, TEMPLATE: MAC_TEMPLATE },
      encoding: "utf8",
    });
    expect(src).toMatch(/^\/\/ vcax: /);
    expect(src).toContain('case "press":');
    expect(src.trimEnd().endsWith("}")).toBe(true);
  });

  // swiftc is only on a Mac; the Linux and Windows jobs skip this.
  it.skipIf(process.platform !== "darwin")(
    "builds the macOS helper",
    async () => {
      const script = await fs.readFile(MAC_TEMPLATE, "utf8");
      const src = /^: <<'VCAX_SWIFT'\n([\s\S]*?)\nVCAX_SWIFT$/m.exec(script)![1];
      await fs.writeFile(path.join(dir, "vcax.swift"), src);
      execFileSync("swiftc", ["-o", path.join(dir, "vcax"), path.join(dir, "vcax.swift")], {
        stdio: ["ignore", "pipe", "pipe"],
      });
      const out = execFileSync(path.join(dir, "vcax"), ["scale"], { encoding: "utf8" });
      expect(Number(out)).toBeGreaterThanOrEqual(1);
    },
    120_000,
  );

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
        PLATFORM: "android",
        APP_ID: "com.example.app",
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
      framework: "android",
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

describe("routes whose names are alike", () => {
  const urls = ["/a-b", "/a/b", "/", "/home"];

  it("keeps their ids, folders and shots apart", async () => {
    const script = await fs.readFile(TEMPLATE, "utf8");
    const slug = /^slug\(\) \{\n[\s\S]*?\n\}\n/m.exec(script)![0];
    const folders = execFileSync(
      "bash",
      ["-c", `${slug}for u in ${urls.join(" ")}; do slug "$u"; done`],
      { encoding: "utf8" },
    )
      .trim()
      .split("\n");
    expect(new Set(folders).size).toBe(urls.length);

    const rows = urls.map((url, i) => {
      const file = `screenshots/${folders[i]}/default/phone.png`;
      return [url, url, "default", "default", "Default", "phone", file, ""].join("\t") + "\n";
    });
    for (const f of folders) {
      await fs.mkdir(path.join(dir, "screenshots", f, "default"), { recursive: true });
      await fs.writeFile(
        path.join(dir, "screenshots", f, "default/phone.png"),
        pngHeader(1080, 2400),
      );
    }
    await fs.writeFile(path.join(dir, "shots.tsv"), rows.join(""));
    execFileSync("node", ["-"], {
      input: await runWriter(),
      env: {
        ...process.env,
        OUT: dir,
        RUN_ID: "2027-01-01T00-00-00-000Z",
        PLATFORM: "android",
        APP_ID: "com.example.app",
        SITE: "com.example.app",
        TITLE: "Example",
        DEVICES_SPEC: "phone 1080 2400 420\n",
        ONLY_DEVICE: "",
      },
      stdio: ["pipe", "pipe", "pipe"],
    });
    const manifest = JSON.parse(
      await fs.readFile(path.join(dir, "crawl-map.json"), "utf8"),
    ) as Manifest;
    const written = JSON.parse(await fs.readFile(path.join(dir, "viewer-data.json"), "utf8"));
    expect(manifest.routes.map((r) => r.url)).toEqual(urls);
    expect(manifest.routes[0].id).toBe("a-b");
    expect(new Set(manifest.routes.map((r) => r.id)).size).toBe(urls.length);
    // The folders are the ones a crawl would use, /home's included.
    expect(written).toEqual(JSON.parse(JSON.stringify(toViewerData(manifest))));
    const data = parseViewerData(written);
    expect(new Set(data.tiles.map((t) => t.id)).size).toBe(urls.length);
    expect(data.tiles.map((t) => t.routePath)).toEqual(folders);
  });
});

describe("putting the Android device back", () => {
  /** Sets the device up, shoots at another size and restores, with `sh_` a fake device. */
  const roundTrip = async (before: Record<string, string>): Promise<Record<string, string>> => {
    const script = await fs.readFile(TEMPLATE, "utf8");
    const section = /^# Device state to put back afterwards\.[\s\S]*?(?=^main\(\) \{)/m.exec(
      script,
    );
    if (!section) throw new Error("no device state section in the Android template");
    const state = path.join(dir, "device");
    await fs.mkdir(state);
    for (const [k, v] of Object.entries(before)) await fs.writeFile(path.join(state, k), v);
    // One file per setting; no file is a setting that isn't there.
    const device = `
sh_() {
  case "$1 $2" in
    "wm size" | "wm density")
      if [ $# = 2 ]; then
        echo "Physical $2: 1"
        [ ! -f "$STATE/$2" ] || printf 'Override %s: %s\\r\\n' "$2" "$(cat "$STATE/$2")"
      elif [ "$3" = reset ]; then rm -f "$STATE/$2"
      else printf %s "$3" >"$STATE/$2"; fi ;;
    "settings get") if [ -f "$STATE/$4" ]; then cat "$STATE/$4"; else echo null; fi ;;
    "settings put") printf %s "$5" >"$STATE/$4" ;;
    "settings delete") rm -f "$STATE/$4" ;;
  esac
}
`;
    execFileSync(
      "bash",
      [
        "-c",
        `set -euo pipefail\n${device}${section[0]}
setup_device
sh_ wm size 1600x2560
sh_ wm density 320
restore_device`,
      ],
      { env: { ...process.env, STATE: state }, stdio: ["ignore", "pipe", "pipe"] },
    );
    const after: Record<string, string> = {};
    for (const k of await fs.readdir(state))
      after[k] = await fs.readFile(path.join(state, k), "utf8");
    return after;
  };

  it("restores the size, density and settings it had", async () => {
    const own = {
      size: "1080x2280",
      density: "480",
      sysui_demo_allowed: "0",
      window_animation_scale: "0.5",
    };
    expect(await roundTrip(own)).toEqual(own);
  });

  it("leaves no override or setting behind on a device that had none", async () => {
    expect(await roundTrip({})).toEqual({});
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

describe("finding what to tap on iOS", () => {
  /** An element of AXe's describe-ui tree. */
  const el = (
    type: string,
    label: string | null,
    frame: [number, number, number, number],
    extra: Record<string, unknown> = {},
  ) => ({
    type,
    AXLabel: label,
    AXUniqueId: null,
    AXValue: null,
    enabled: true,
    frame: { x: frame[0], y: frame[1], width: frame[2], height: frame[3] },
    children: [],
    ...extra,
  });
  // A SwiftUI screen: the app element carries the app's name, a disabled button shares
  // its label with an enabled one, a list cell joins its texts, fields have no label.
  const dump = JSON.stringify([
    el("Application", "Fixture", [0, 0, 402, 874], {
      children: [
        el("Heading", "Settings", [16, 119.6, 133, 40.6]),
        el("Button", "Save", [16, 200, 370, 44], { enabled: false }),
        el("Button", "Save", [16, 260, 370, 44]),
        el("Cell", "Kindred, Octavia E. Butler", [0, 320, 402, 60]),
        el("StaticText", "Shipping\nFree over $50", [16, 400, 200, 40]),
        el("TextField", null, [16, 460, 370, 44], { AXValue: "Name" }),
        el("SecureTextField", null, [16, 510, 370, 44], { AXValue: "Password" }),
        el("Button", "Close", [350, 62, 44, 44], { AXUniqueId: "close-button" }),
      ],
    }),
  ]);
  const find = (attr: string, value: string, d = dump) => findEl(d, attr, value, IOS_TEMPLATE);

  it("prefers an enabled match to an earlier disabled one", async () => {
    expect(await find("label", "save")).toBe("16 260 370 44");
  });

  it("prefers a control to an earlier text with the same label", async () => {
    // Flutter on iOS: a card's "Sign in" title comes before its "Sign in" button.
    const d = JSON.stringify([
      el("Application", "Fixture", [0, 0, 402, 874], {
        children: [
          el("GenericElement", "Sign in", [0, 311, 402, 252]),
          el("TextField", "Password", [12, 415, 378, 56]),
          el("Button", "Sign in", [166, 487, 70, 48]),
          el("StaticText", "New\nTab 2 of 3", [134, 118, 134, 74]),
        ],
      }),
    ]);
    expect(await find("label", "Sign in", d)).toBe("166 487 70 48");
    expect(await find("label", "New", d)).toBe("134 118 134 74");
  });

  it("matches a whole label, one line of it, or one comma-separated part", async () => {
    expect(await find("label", "Settings")).toBe("16 120 133 41");
    expect(await find("label", "Octavia E. Butler")).toBe("0 320 402 60");
    expect(await find("label", "free over $50")).toBe("16 400 200 40");
    expect(await find("label", "Octavia")).toBe("");
  });

  it("never matches the app element itself", async () => {
    expect(await find("label", "Fixture")).toBe("");
  });

  it("finds by identifier, whole only, and by value", async () => {
    expect(await find("id", "close-button")).toBe("350 62 44 44");
    expect(await find("id", "close")).toBe("");
    expect(await find("value", "name")).toBe("16 460 370 44");
  });

  it("finds the nth text field, secure ones included", async () => {
    expect(await find("field", "2")).toBe("16 510 370 44");
    expect(await find("field", "3")).toBe("");
  });

  it("finds nothing when AXe can't read the screen", async () => {
    expect(await find("label", "Save", "Error: No translation object returned")).toBe("");
  });

  it("matches straight and curly apostrophes and quotes alike", async () => {
    const d = JSON.stringify([
      el("Application", "Fixture", [0, 0, 402, 874], {
        children: [
          el("Button", "Don’t Allow", [20, 500, 180, 44]),
          el("StaticText", "“Fixture” Would Like to Send You Notifications", [20, 400, 360, 60]),
        ],
      }),
    ]);
    expect(await find("label", "Don't allow", d)).toBe("20 500 180 44");
    expect(await find("label", '"Fixture" Would Like to Send You Notifications', d)).toBe(
      "20 400 360 60",
    );
  });

  describe("in AXe's agent read, when the tree misses it (a sheet)", () => {
    /** One page of AXe's agent read: rows are ref|action|role|label|value|id. */
    const page = (
      targets: string[],
      text: string[] = [],
      totalRows = targets.length + text.length,
    ) => JSON.stringify({ data: { capture: { snapshotID: "SNAP-1", totalRows, targets, text } } });
    const agentFind = (attr: string, value: string, pages: string[]) =>
      findEl("[]", attr, value, IOS_TEMPLATE, pages);

    it("returns the snapshot and ref to tap", async () => {
      // The tree (empty here, as for a sheet) is read first; the agent read only when it misses.
      const p = page(["e19|tap|button|Trending||", "e181|tap|button|Cancel||"]);
      expect(await agentFind("label", "cancel", [p])).toBe("ref SNAP-1 e181");
      expect(await agentFind("label", "Nowhere", [p])).toBe("");
    });

    it("prefers a control to a text with the same label", async () => {
      const p = page(
        ["e22|tap|button|Add Account||person.badge.plus"],
        ["e9|text|text|Add Account||"],
      );
      expect(await agentFind("label", "Add Account", [p])).toBe("ref SNAP-1 e22");
      expect(await agentFind("id", "person.badge.plus", [p])).toBe("ref SNAP-1 e22");
    });

    it("reads every page", async () => {
      const first = page(["e1|tap|button|One||"], [], 70);
      const second = page(["e70|tap|button|Seventy||"], [], 70);
      expect(await agentFind("label", "Seventy", [first, second])).toBe("ref SNAP-1 e70");
    });

    it("keeps a | inside a label, and finds fields and values", async () => {
      const p = page([
        "e5|tap|button|Ice | Cubes, 2h||",
        "e195|typeText|text-field||Instance URL|",
        "e196|typeText|secure-text-field||Password|",
      ]);
      expect(await agentFind("label", "Ice | Cubes", [p])).toBe("ref SNAP-1 e5");
      expect(await agentFind("value", "instance url", [p])).toBe("ref SNAP-1 e195");
      expect(await agentFind("field", "2", [p])).toBe("ref SNAP-1 e196");
    });
  });
});
