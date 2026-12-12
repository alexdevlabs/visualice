# Websites

visualice crawls a website in a browser and finds its pages and states on its own: it
follows links and opens menus, modals, accordions and forms. Every page and state is
shot on every device you configure, and opens in the viewer on one zoomable canvas. It
works on any site you can reach from your machine: production, staging or `localhost`.

## Get started

With Claude Code and the plugin installed (see [Getting started](../../site/guide/getting-started.md)):

```
/visualice https://your.site
```

The agent maps the site, shows you the plan, explores each kind of page and captures
everything. Without an agent, the CLI does the crawl on its own:

```bash
npx visualice crawl https://your.site   # find pages and states, and screenshot them
npx visualice serve --open              # browse the results
```

## What it needs

- Node 22.18 or newer.
- Chromium, which `visualice doctor` downloads for you. Firefox and WebKit work too,
  per device (see [Configuration](../configuration.md)).
- A site you own or are allowed to test. A site behind a login needs a login recipe:
  see [Logging in](../../skills/visualice/references/auth.md).

## Screen sizes

A site gets two devices when the config names none: `desktop`, 1440×900 at pixel ratio
2, and `mobile`, 390×844 at pixel ratio 3, with touch. States are also probed at the
mobile size, so a hamburger menu that only exists on phones is found too. Set `devices`
in the config for other sizes, a tablet, a dark mode or another browser engine.

## Limits

- Discovery finds what's reachable by links and by clicking. A page nothing links to
  needs a line in `visualice.routes.md`, and a state behind data (a cart with items, a
  form error) needs an explorer or a recipe: [The explore flow](../../skills/visualice/references/explore-mode.md).
- Triggers that would change data on the site are blocked and left out, so nothing is
  sent, deleted or bought while it crawls.

[Crawling](../crawling.md) has the commands, the files a crawl keeps, and how discovery
works.

## Try it

The sample is a coffee blog, Third Pour, with articles, a contact form, a login and a
dashboard. [Its catalogue](https://alexdevlabs.github.io/visualice/demo/) is one
`visualice crawl`, shot on a desktop and a phone. It ships in the npm package, so you
can try it without cloning anything:

```bash
npx visualice fixture --open      # browse the blog
npx visualice demo-crawl          # crawl it: every page and state, on every device
npx visualice serve --open        # open the catalogue
```

In this repo the blog's source is [`samples/web/src`](../../samples/web/src).
