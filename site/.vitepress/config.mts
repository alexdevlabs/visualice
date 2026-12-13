import path from "node:path";
import { defineConfig, type MarkdownRenderer } from "vitepress";

/**
 * The docs site. Pages are the repo's own Markdown, read where it lives: GitHub, the
 * plugin and this site all show the same files. `npm run site` builds it with the
 * demo and serves it locally; `.github/workflows/pages.yml` deploys it.
 */

const REPO = "https://github.com/alexdevlabs/visualice";
const DESCRIPTION =
  "See every screen at once: every page and state of your website or app, on every device, on one canvas you can zoom through.";
const ROOT = path.resolve(import.meta.dirname, "..", "..");
/** Where Pages serves the site; a link to it from the repo's Markdown stays on this site. */
const SITE_URL = "https://alexdevlabs.github.io/visualice/";

/** Source file (repo-relative) → page. Everything else in the repo isn't a page. */
const PAGES: Record<string, string> = {
  "site/index.md": "index.md",
  "site/guide/getting-started.md": "guide/getting-started.md",
  "site/guide/samples.md": "guide/samples.md",
  "skills/visualice/references/explore-mode.md": "guide/explore.md",
  "docs/crawling.md": "guide/crawling.md",
  "docs/platforms/websites.md": "guide/websites.md",
  "docs/platforms/electron.md": "guide/electron.md",
  "docs/platforms/android-webview.md": "guide/android-webview.md",
  "docs/platforms/android.md": "guide/android.md",
  "docs/platforms/ios.md": "guide/ios.md",
  "docs/platforms/macos.md": "guide/macos.md",
  "docs/native.md": "guide/native.md",
  // Where pages that moved used to be: each points at the pages that replaced it.
  "site/guide/apps.md": "guide/apps.md",
  "skills/visualice/references/update-mode.md": "guide/updating.md",
  "docs/configuration.md": "guide/configuration.md",
  "skills/visualice/references/auth.md": "guide/auth.md",
  "docs/viewer.md": "guide/viewer.md",
  "skills/visualice/references/cli.md": "guide/cli.md",
  "docs/library.md": "guide/library.md",
  "CHANGELOG.md": "changelog.md",
  "CONTRIBUTING.md": "contributing.md",
};

/**
 * The files link to each other by repo path (`../skills/visualice/references/cli.md`),
 * which is right on GitHub. Here a link to another page goes to that page, and a link
 * to any other repo file goes to it on GitHub.
 */
function repoLinks(md: MarkdownRenderer) {
  md.core.ruler.push("repo-links", (state) => {
    const env = state.env as { realPath?: string; path?: string };
    const from = path.relative(ROOT, env.realPath ?? env.path ?? "");
    for (const block of state.tokens) {
      for (const t of block.children ?? []) {
        if (t.type !== "link_open") continue;
        const href: string = t.attrGet("href") ?? "";
        if (href.startsWith(SITE_URL)) {
          t.attrSet("href", `/${href.slice(SITE_URL.length)}`);
          continue;
        }
        if (!href || /^([a-z]+:|#|\/)/i.test(href)) continue;
        const [file, hash] = href.split("#");
        const target = path.posix.normalize(path.posix.join(path.posix.dirname(from), file));
        const page = PAGES[target];
        t.attrSet(
          "href",
          page
            ? `/${page.replace(/(index)?\.md$/, "")}${hash ? `#${hash}` : ""}`
            : `${REPO}/blob/main/${target}${hash ? `#${hash}` : ""}`,
        );
      }
    }
  });
}

export default defineConfig({
  title: "visualice",
  description: DESCRIPTION,
  base: "/visualice/",
  srcDir: "..",
  // The repo's other Markdown (dot-folders like .visualice/ are skipped already).
  srcExclude: [
    "README.md",
    "AGENTS.md",
    "CLAUDE.md",
    "SECURITY.md",
    "PLAN.md",
    "agents/**",
    "samples/**",
    "commands/**",
    "skills/visualice/SKILL.md",
    "src/**",
    "tests/**",
    "viewer/**",
    "scripts/**",
    "assets/**",
    "coverage/**",
    "site/public/**",
  ],
  rewrites: PAGES,
  cleanUrls: true,
  // The demo is added to the build output after VitePress runs (scripts/site.ts).
  ignoreDeadLinks: [/^\/demo(-site|-android|-ios|-macos)?\//],
  lastUpdated: true,
  head: [
    ["link", { rel: "icon", type: "image/svg+xml", href: "/visualice/favicon.svg" }],
    ["meta", { name: "theme-color", content: "#e8492a" }],
    // The card a shared link shows (assets/og.png, copied in by scripts/site.ts).
    ["meta", { property: "og:type", content: "website" }],
    ["meta", { property: "og:site_name", content: "visualice" }],
    ["meta", { property: "og:image", content: "https://alexdevlabs.github.io/visualice/og.png" }],
    ["meta", { property: "og:image:width", content: "1200" }],
    ["meta", { property: "og:image:height", content: "630" }],
    ["meta", { name: "twitter:card", content: "summary_large_image" }],
  ],
  // og:title and og:description follow each page's own title and description.
  transformPageData(page) {
    page.frontmatter.head ??= [];
    page.frontmatter.head.push(
      ["meta", { property: "og:title", content: page.title || "visualice" }],
      ["meta", { property: "og:description", content: page.description || DESCRIPTION }],
    );
  },
  // srcDir is the repo root, so say where the site's own public files are.
  vite: { publicDir: path.join(ROOT, "site", "public") },
  markdown: {
    config: repoLinks,
    // Code blocks are dark in both themes, like the viewer's.
    theme: { light: "github-dark", dark: "github-dark" },
  },
  themeConfig: {
    logo: { src: "/mark.svg", alt: "" },
    siteTitle: false, // drawn by the theme's Layout, with "lice" in the accent
    nav: [
      { text: "Guide", link: "/guide/getting-started", activeMatch: "/guide/" },
      {
        text: "Live demos",
        items: [
          { text: "Website", link: "/demo/", target: "_blank", rel: "noopener" },
          { text: "Android app", link: "/demo-android/", target: "_blank", rel: "noopener" },
          { text: "iOS app", link: "/demo-ios/", target: "_blank", rel: "noopener" },
          { text: "macOS app", link: "/demo-macos/", target: "_blank", rel: "noopener" },
        ],
      },
      { text: "Changelog", link: "/changelog" },
    ],
    sidebar: [
      {
        text: "Start",
        items: [
          { text: "Getting started", link: "/guide/getting-started" },
          { text: "The explore flow", link: "/guide/explore" },
        ],
      },
      {
        // The same targets, names and order as the home page's "Works on" list.
        text: "Platforms",
        items: [
          { text: "Websites", link: "/guide/websites" },
          { text: "Electron desktop apps", link: "/guide/electron" },
          { text: "Android WebView apps", link: "/guide/android-webview" },
          { text: "Android apps", link: "/guide/android" },
          { text: "iOS apps", link: "/guide/ios" },
          { text: "macOS apps", link: "/guide/macos" },
        ],
      },
      {
        text: "Guide",
        items: [
          { text: "Crawling", link: "/guide/crawling" },
          { text: "How native capture works", link: "/guide/native" },
          { text: "Updating after code changes", link: "/guide/updating" },
          { text: "Configuration", link: "/guide/configuration" },
          { text: "Logging in", link: "/guide/auth" },
          { text: "The viewer", link: "/guide/viewer" },
        ],
      },
      {
        text: "Reference",
        items: [
          { text: "CLI", link: "/guide/cli" },
          { text: "Using it as a library", link: "/guide/library" },
          { text: "Changelog", link: "/changelog" },
          { text: "Contributing", link: "/contributing" },
        ],
      },
    ],
    socialLinks: [
      { icon: "github", link: REPO },
      { icon: "npm", link: "https://www.npmjs.com/package/visualice" },
    ],
    search: { provider: "local" },
    editLink: { pattern: `${REPO}/edit/main/:path`, text: "Edit this page on GitHub" },
    footer: { message: "MIT licensed.", copyright: "Only crawl sites you own or may test." },
  },
});
