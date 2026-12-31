# How native capture works

visualice catalogues a native [Android](platforms/android.md), [iOS](platforms/ios.md)
or [macOS](platforms/macos.md) app with an agent, not a crawl command. The agent follows
the `visualice-native` skill, and the shots open in the same viewer as a website's. This
page is what they have in common: the steps the agent takes, and the script it leaves
behind. Each platform's page has what it needs, what it does to the device, and its
limits.

It only works on **an app whose source is in the project you're working in**. The
agent reads the source to find every screen and how to open it, and builds the app
itself. An app from a store, or one whose source you don't have, can't be catalogued.

## Get started

In Claude Code, with the plugin installed, open the app's project and run:

```
/visualice-native
```

Or ask Claude to "screenshot every screen of this app". Other agents can follow
[`skills/visualice-native/SKILL.md`](../skills/visualice-native/SKILL.md) directly: it's
plain Markdown.

The agent:

1. checks the tools are there (what [Android](platforms/android.md#what-it-needs),
   [iOS](platforms/ios.md#what-it-needs) and [macOS](platforms/macos.md#what-it-needs)
   need) and builds the app;
2. reads the source for the screens and how to reach each from a cold start: a deep
   link, a direct way in such as an exported activity or a launch argument, or a tap
   path from the first screen (on a Mac, also a menu item or a keyboard shortcut);
3. picks the states worth a shot on each screen (dialogs, sheets, menus, tabs, form
   errors, empty and filled lists) and shows you the plan and the shot count before
   shooting;
4. writes the screen list as a shell script at the project root,
   `visualice.android.sh`, `visualice.ios.sh` or `visualice.macos.sh`;
5. shoots each screen on its own, **looks at every shot**, and fixes the script until
   each one shows the right screen with nothing in the way;
6. shoots everything on a phone and a tablet (a Mac app in a small and a large window),
   and opens the viewer.

## The script

The script is how the catalogue is rerun without the agent. Commit it. The top holds
the app's details and one small function per state; the rest is the machinery that
drives the device and writes the run, which the agent copies unchanged. On Android,
`tap` finds elements by `text`, `desc` or `id`; on iOS and macOS by `label`, `id` or
`value`.

```bash
settings()  { open_link "myapp://app/settings"; }
sign_out()  { settings; tap text "Sign out"; wait_for text "Sign out?"; }

screens() {
  route /settings "Settings"
  state default default "Settings" settings
  state sign-out-dialog modal "Sign out? dialog" sign_out
}
```

```bash
bash visualice.android.sh                      # shoot every state into a new run
ONLY=/settings ONLY_DEVICE=phone bash visualice.android.sh   # one screen, not a run
visualice serve --site=<site> --open           # view it
```

After code changes, build and run the script again: each run sits next to the earlier
ones, and the viewer's version picker switches between them. A rerun shoots everything
again; it doesn't make a change catalogue the way `visualice update` does for a site.
