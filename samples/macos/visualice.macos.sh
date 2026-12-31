#!/usr/bin/env bash
# visualice-native: every screen of a macOS app, shot at each window size into a visualice
# run. Written by an agent following the visualice-native skill; rerun it with
# `bash visualice.macos.sh` to reshoot without the agent.
#
#   bash visualice.macos.sh                  shoot everything into a new run
#   ONLY=/settings bash visualice.macos.sh   shoot one screen into .visualice/native-probe/
#   ONLY_DEVICE=small bash visualice.macos.sh  one window size only (with ONLY, or alone)
#
# Then view it: npx -y visualice@0.3.0 serve --site=<SITE below> --open
#
# Needs swiftc (Xcode or the Command Line Tools: it builds a small helper into
# .visualice/bin/ on first run) and node. The app that runs this script (Terminal, iTerm,
# the Claude app, …) needs Accessibility and Screen Recording, in System Settings ›
# Privacy & Security. The app takes the front of the screen while it runs: leave the
# keyboard and mouse alone until it's done.
#
# It shoots a copy of the app with its own bundle id (BUNDLE.visualice) and its own
# home folder, so each screen starts from nothing and the app's real data is never
# touched; KEEP_DATA=1 shoots the app itself, with its data.
set -euo pipefail

# ---- The app -----------------------------------------------------------------
BUNDLE="com.visualice.thirdpour"     # bundle identifier of the build being shot
APP="build/ThirdPour.app"      # the built .app, relative to the project root
SITE="$BUNDLE-macos"           # folder under .visualice/sites/, and the viewer's site name
TITLE="Third Pour for Mac"     # shown in the viewer
KEEP_DATA=0                    # 1 = shoot the app itself, with its saved data (signed in)
APPEARANCE=""                  # "" = as the Mac is; light or dark switches the whole Mac
                               # for the run and back after (ask the user first)

# Devices: "<name> <width> <height>", the window's size in points. The viewer shows a
# column per device. A size bigger than the screen (below its menu bar) is cut down to
# fit, and the run records the size shot. A window that can't be that size (a
# fixed-size window) is shot at the size it takes.
DEVICES=(
  "small 1024 720"
  "large 1440 900"
)

# Runs before every screen, after the clean start and before the app opens.
before_each() {
  : # cp fixtures/library.json "$APP_HOME/Library/Application Support/MyApp/"
}

# ---- The screens ---------------------------------------------------------------
# One function per state: how to get there from a cold start. Helpers:
#   open_app [args...]     launch the app; `-key value` arguments land in UserDefaults
#   open_link <url>        open a URL (the app's custom scheme) in the app
#   menu <menu> <item> [<sub item>]  choose from the menu bar (menu Edit Find "Find…")
#   shortcut <keys>        a key combination: shortcut cmd+, / shortcut cmd+shift+n
#   tap <label|id|value> <text>  press the element whose label (title, description,
#                          placeholder or text) / accessibility identifier / value
#                          matches (case-insensitive, whole label or one line or
#                          comma-separated part of it; … matches ...); a text in a list
#                          row selects the row. Waits for it to appear, without the mouse
#   tap field <n>          focus the nth text field on screen
#   context_menu <label|id|value> <text>  open the element's right-click menu
#   show_window <title>    bring the app's window with that title to the front: the shot
#                          is always the front window (Settings, a second window)
#   type_text <text>       type into the focused field
#   key <return|escape|tab|backspace|delete|up|down|left|right|space>   press a key
#   wait_for <label|id|value|field> <text>   wait until the element is on screen
#   wait_gone <label|id|value|field> <text>  wait until it has gone (a closed sheet)
#   scroll <up|down|left|right> [<label>]  scroll the main (or labelled) scroll area
#   tap_at <x%> <y%>       click a point in percent of the window (decimals work), for
#                          what has no label; this one moves the mouse
#   pause <seconds>
# $DEVICE is the window size being shot (its name in DEVICES), for a screen reached a
# different way in a small window:
#   if [ "$DEVICE" = small ]; then tap label "Show Sidebar"; fi
# $APP_HOME is the app's home folder for this screen (the real one with KEEP_DATA=1).
# To see what a screen offers: ONLY=/route bash visualice.macos.sh writes an outline of
# it next to each probe shot (<device>.tree.txt).
# Third Pour opens on the Journal with the first brew selected. Links pick the section
# (thirdpour://beans, thirdpour://brews/<id>); the Brew Timer and Settings are their
# own windows, and the shot is whichever window is in front.
journal()        { open_link "thirdpour://journal"; wait_for label "Pour schedule"; }
journal_sort()   { journal; tap label "Sort"; wait_for label "Rating"; }
journal_row()    { journal; context_menu label "Chemex · 30 g → 500 g"; wait_for label "Duplicate"; }
journal_delete() { journal; menu Brew "Delete Brew..."; wait_for label "Delete this brew?"; }
journal_none()   { journal; tap field 1; type_text "lemonade"; wait_for label "No Results for “lemonade”"; }
new_brew()       { journal; shortcut cmd+n; wait_for label "Save Brew"; }
new_brew_empty() { new_brew; tap field 1; type_text "x"; tap label "Save Brew"
                   wait_for label "Choose a bean to save this brew"; }
brew()           { open_link "thirdpour://brews/4"; wait_for label "Blackcurrant and grapefruit, bright and juicy. Shared with Sam; the last of this bag is for Saturday."; }
brew_more()      { brew; tap label "More"; wait_for label "Export as PDF..."; }
favorites()      { open_link "thirdpour://favorites"; wait_for label "Pour schedule"; }
beans()          { open_link "thirdpour://beans"; wait_for label "Finca Deborah"; }
bean()           { open_link "thirdpour://beans/3"; wait_for label "Pour schedule"; }
insights()       { open_link "thirdpour://insights"; wait_for label "Ratio and rating"; }
timer()          { open_link "thirdpour://timer"; wait_for label "Second pour"; show_window "Brew Timer"; }
settings()       { open_app; shortcut "cmd+,"; wait_for label "Show the ratio in the brew list"; }
brewing()        { settings; tap label "Brewing"; wait_for label "Play a sound at each pour"; }
account()        { settings; tap label "Account"; wait_for label "Sync my journal with iCloud"; }
sign_out()       { account; tap label "Sign Out..."; wait_for label "Sign out of Third Pour?"; }

screens() {
  route /journal "Journal"
  state default default "Journal" journal
  state sort menu "Sort menu" journal_sort
  state row-menu menu "A brew's context menu" journal_row
  state delete modal "Delete this brew? dialog" journal_delete
  state no-results other "No search results" journal_none
  state new-brew modal "New Brew sheet" new_brew
  state new-brew-errors validation "New Brew errors" new_brew_empty
  route /brews/4 "Kiambu AA, Chemex"
  state default default "Kiambu AA, Chemex" brew
  state more menu "More menu" brew_more
  route /favorites "Favorites"
  state default default "Favorites" favorites
  route /beans "Beans"
  state default default "Beans" beans
  route /beans/3 "Kiambu AA"
  state default default "Kiambu AA" bean
  route /insights "Insights"
  state default default "Insights" insights
  route /timer "Brew Timer"
  state default default "Brew Timer" timer
  route /settings "Settings"
  state default default "General" settings
  state brewing tab "Brewing" brewing
  state account tab "Account" account
  state sign-out modal "Sign out? alert" sign_out
}

# ---- The machinery (no need to edit below) ----------------------------------------
fail() { echo "$*" >&2; exit 1; }

# The helper: the Swift source below, built once per version into .visualice/bin/.
VCAX=""
build_helper() {
  local src hash
  src=$(sed -n "/^: <<'VCAX_SWIFT'\$/,/^VCAX_SWIFT\$/p" "$0" | sed '1d;$d')
  [ -n "$src" ] || fail "the helper's source is missing from $0"
  hash=$(printf '%s' "$src" | shasum | cut -c1-12)
  VCAX=".visualice/bin/vcax-$hash"
  [ -x "$VCAX" ] && return
  command -v swiftc >/dev/null || fail "swiftc is missing: xcode-select --install"
  mkdir -p .visualice/bin
  printf '%s\n' "$src" >".visualice/bin/vcax.swift"
  echo "building the helper ($VCAX)…" >&2
  swiftc -O -o "$VCAX.tmp" ".visualice/bin/vcax.swift" >&2 || fail "could not build the helper"
  mv "$VCAX.tmp" "$VCAX"
}
vcax() { "$VCAX" "$1" "$PID" "${@:2}"; }
check_access() {
  local rc=0
  "$VCAX" check || rc=$?
  case $rc in
    0) ;;
    3) fail "no Accessibility permission: System Settings › Privacy & Security › Accessibility, turn on the app running this script (Terminal, iTerm, the Claude app, …), then run again" ;;
    4) fail "no Screen Recording permission: System Settings › Privacy & Security › Screen & System Audio Recording, turn on the app running this script (Terminal, iTerm, the Claude app, …), quit and reopen it, then run again" ;;
    *) fail "the helper failed its permission check ($rc)" ;;
  esac
}

PID=""
running() { [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; }
quit_app() {
  running || { PID=""; return 0; }
  kill "$PID" 2>/dev/null || true
  local n
  for n in $(seq 1 25); do running || break; sleep 0.2; done
  running && kill -9 "$PID" 2>/dev/null || true
  wait "$PID" 2>/dev/null || true
  PID=""
}
# In front, so the window is drawn active and keys reach it. macOS only lets the front
# app hand over focus, so it goes through Launch Services (`open -a`), which also
# reaches an app on another Space.
to_front() {
  vcax front && return 0
  local n
  open -a "$RUN_APP"
  for n in $(seq 1 20); do vcax front && return 0; sleep 0.1; done
  fail "the app would not come to the front"
}
# The window, once it's up: "<id> <x> <y> <w> <h> <scale>".
window_of() {
  local n w
  for n in $(seq 1 40); do
    running || fail "the app quit (did it crash? see $LOG)"
    w=$(vcax window 2>/dev/null) && { echo "$w"; return 0; }
    sleep 0.25
  done
  fail "the app opened no window within 10s (see $LOG)"
}
open_app() {
  quit_app
  if [ "$KEEP_DATA" = 1 ]; then
    "$RUN_APP/Contents/MacOS/$EXEC" -ApplePersistenceIgnoreState YES "$@" >>"$LOG" 2>&1 </dev/null &
  else
    CFFIXED_USER_HOME="$APP_HOME" "$RUN_APP/Contents/MacOS/$EXEC" -ApplePersistenceIgnoreState YES "$@" >>"$LOG" 2>&1 </dev/null &
  fi
  PID=$!
  window_of >/dev/null
  to_front
  local got
  got=$(vcax size "$W" "$H" "$WX" "$WY") || fail "could not size the window"
  [ "$got" = "$W $H" ] || [ -n "${SIZE_WARNED:-}" ] ||
    { echo "  ! the window took $got, not $W $H" >&2; SIZE_WARNED=1; }
  settle || true
}
# The URL goes to the running copy: Launch Services would otherwise pick whichever app
# owns the scheme. A SwiftUI app may open it in a new window: that one is sized too.
open_link() {
  running || open_app
  open -a "$RUN_APP" "$1" || fail "could not open $1"
  sleep 0.5
  to_front
  vcax size "$W" "$H" "$WX" "$WY" >/dev/null || true
  settle || true
}
menu() { to_front; vcax menu "$@" >/dev/null || exit 1; }
show_window() {
  local n
  for n in $(seq 1 16); do vcax raise "$1" 2>/dev/null && { settle 4 || true; return 0; }; sleep 0.25; done
  fail "no window titled \"$1\""
}
shortcut() { to_front; vcax shortcut "$1" || exit 1; }
type_text() { vcax type "$1" || exit 1; }
key() { vcax key "$1" || exit 1; }
pause() { sleep "$1"; }
find_el() { # find_el <label|id|value|field> <text>: "<role> <x> <y> <w> <h>", or nothing
  case "$1" in label | id | value | field) ;; *) fail "$1 is not label, id, value or field" ;; esac
  vcax find "$1" "$2" 2>/dev/null || true
}
look_for() {
  local b="" n
  for n in 1 2 3 4 5 6 7 8; do
    b=$(find_el "$1" "$2"); [ -n "$b" ] && { echo "$b"; return 0; }
    sleep 0.5
  done
  return 1
}
wait_for() { look_for "$1" "$2" >/dev/null || fail "nothing with $1 \"$2\" on screen"; }
wait_gone() {
  local n
  for n in $(seq 1 20); do
    [ -z "$(find_el "$1" "$2")" ] && return 0
    sleep 0.5
  done
  fail "$1 \"$2\" is still on screen"
}
tap() {
  look_for "$1" "$2" >/dev/null || fail "nothing with $1 \"$2\" on screen"
  vcax press "$1" "$2" >/dev/null || exit 1
  settle 4 || true
}
context_menu() {
  look_for "$1" "$2" >/dev/null || fail "nothing with $1 \"$2\" on screen"
  vcax showmenu "$1" "$2" || exit 1
  settle 4 || true
}
scroll() { vcax scroll "$@" || exit 1; settle 4 || true; }
# n percent of a size, as whole points (n may have decimals: 7.5).
pct() { awk -v s="$1" -v n="$2" 'BEGIN { printf "%d", s * n / 100 }'; }
tap_at() {
  local id x y w h scale win
  win=$(window_of) || exit 1
  read -r id x y w h scale <<<"$win"
  to_front
  vcax click $(( x + $(pct "$w" "$1") )) $(( y + $(pct "$h" "$2") )) || exit 1
  settle 4 || true
}

# The shot: the front window, or, when a menu or popover is open over it, the part of
# the screen that holds both.
grab() { # grab <file>
  local id x y w h scale over win
  running || fail "the app quit (did it crash? see $LOG)"
  win=$(window_of) || exit 1
  read -r id x y w h scale <<<"$win"
  over=$(vcax overlays 2>/dev/null || true)
  if [ -n "$over" ]; then
    read -r x y w h <<<"$over"
    screencapture -x -R "$x,$y,$w,$h" "$1" 2>/dev/null
  else
    screencapture -x -o -l "$id" "$1" 2>/dev/null
  fi
  [ -s "$1" ] || fail "screencapture made no image (Screen Recording permission?)"
}
# Wait until two grabs in a row are identical: animations and loading done.
# Fails if the window still changes after <tries> grabs (10 by default, about 4s).
settle() { # settle [tries]
  local tmp a b n
  tmp=$(mktemp -d)
  grab "$tmp/s.png"; a=$(cksum <"$tmp/s.png")
  for n in $(seq 1 "${1:-10}"); do
    sleep 0.3
    grab "$tmp/s.png"; b=$(cksum <"$tmp/s.png")
    [ "$a" = "$b" ] && { rm -rf "$tmp"; return 0; }
    a=$b
  done
  rm -rf "$tmp"
  return 1
}

# A clean start: the copy's preferences, sandbox container, saved window state and home
# folder go. They are the copy's own (BUNDLE.visualice), never the app's.
fresh() {
  quit_app
  if [ "$KEEP_DATA" != 1 ]; then
    defaults delete "$RUN_BUNDLE" >/dev/null 2>&1 || true
    rm -rf "$HOME/Library/Containers/$RUN_BUNDLE" "$HOME/Library/Saved Application State/$RUN_BUNDLE.savedState" "$APP_HOME"
    mkdir -p "$APP_HOME/Library/Application Support" "$APP_HOME/Library/Caches" "$APP_HOME/Documents"
  fi
  before_each
}

# A state's function, in a subshell that says which app it left open, even on failure.
# Any step that fails fails the state: run it as `set +e; out=$(run_state f); rc=$?`,
# never in an `if` or with `||`, where bash would ignore the `set -e`.
run_state() {
  trap 'echo "PID=$PID"' EXIT
  set -e
  "$1" 2>&1
  settle || echo "  ! window still changing after 4s; shooting anyway" >&2
}

ROUTE_URL="" ROUTE_TITLE=""
route() { ROUTE_URL=$1 ROUTE_TITLE=$2; }
# A route's folder. / is "home", so /home gets another name (the one a crawl gives it).
slug() {
  local s=${1#/}; s=${s%/}
  case "$s" in "") echo home ;; home) echo home__p-fb365c ;; *) echo "$s" ;; esac
}

state() {
  local id=$1 kind=$2 label=$3 fn=$4 rslug file out rc ok=0
  [ -z "${ONLY:-}" ] || [ "$ONLY" = "$ROUTE_URL" ] || return 0
  rslug=$(slug "$ROUTE_URL")
  file="screenshots/$rslug/$id/$DEVICE.png"
  mkdir -p "$OUT/$(dirname "$file")"
  printf '  %s %s on %s… ' "$ROUTE_URL" "$id" "$DEVICE" >&2
  # A failed state gets one more try from a clean start before it counts as failed.
  fresh
  set +e; out=$(run_state "$fn"); rc=$?; set -e
  if [ "$rc" != 0 ]; then
    PID=$(printf '%s\n' "$out" | sed -n 's/^PID=//p' | tail -1); quit_app
    printf 'retrying… ' >&2
    fresh
    set +e; out=$(run_state "$fn"); rc=$?; set -e
  fi
  [ "$rc" != 0 ] || ok=1
  # The function ran in a subshell: take over the app it opened.
  PID=$(printf '%s\n' "$out" | sed -n 's/^PID=//p' | tail -1)
  if [ "$ok" = 1 ] && [ -n "$PID" ] && out=$( { to_front && grab "$OUT/$file"; } 2>&1); then
    [ -z "${ONLY:-}" ] || vcax tree >"$OUT/${file%.png}.tree.txt" 2>/dev/null || true
    printf 'ok\n' >&2
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t\n' "$ROUTE_URL" "$ROUTE_TITLE" "$id" "$kind" "$label" "$DEVICE" "$file" >>"$OUT/shots.tsv"
  else
    [ -n "$PID" ] || out="the state's function opened no app (call open_app or open_link first)"
    out=$(printf '%s\n' "$out" | grep -v '^PID=' | tail -1 || true); out=${out//$'\t'/ }
    [ -n "$out" ] || out="a step of $fn failed without a message"
    printf 'FAILED: %s\n' "$out" >&2
    printf '%s\t%s\t%s\t%s\t%s\t%s\t\t%s\n' "$ROUTE_URL" "$ROUTE_TITLE" "$id" "$kind" "$label" "$DEVICE" "$out" >>"$OUT/shots.tsv"
  fi
  quit_app
}

# The copy that is shot: BUNDLE.visualice, signed for this Mac only. Made fresh each run.
prepare_app() {
  EXEC=$(plutil -extract CFBundleExecutable raw "$APP/Contents/Info.plist") || fail "$APP has no CFBundleExecutable"
  if [ "$KEEP_DATA" = 1 ]; then
    RUN_APP=$(cd "$APP" && pwd) RUN_BUNDLE=$BUNDLE APP_HOME=$HOME
    return
  fi
  RUN_BUNDLE="$BUNDLE.visualice"
  RUN_APP="$(pwd)/.visualice/macos/$(basename "$APP")"
  APP_HOME="$(pwd)/.visualice/macos/home"
  rm -rf "$RUN_APP"; mkdir -p "$(dirname "$RUN_APP")"
  cp -R "$APP" "$RUN_APP"
  plutil -replace CFBundleIdentifier -string "$RUN_BUNDLE" "$RUN_APP/Contents/Info.plist"
  codesign --force --deep --preserve-metadata=entitlements --sign - "$RUN_APP" >/dev/null 2>&1 ||
    fail "could not sign the copy of $APP"
}
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
ORIGINAL_DARK=""
set_appearance() {
  [ -n "$APPEARANCE" ] || return 0
  ORIGINAL_DARK=$(osascript -e 'tell application "System Events" to tell appearance preferences to get dark mode')
  osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $([ "$APPEARANCE" = dark ] && echo true || echo false)" ||
    fail "could not switch the Mac to $APPEARANCE (allow the app running this script to control System Events)"
}
# Put things back: the app quit, the Mac's appearance, and the copy out of Launch
# Services (so the app's links keep opening the app, not the copy).
restore() {
  quit_app
  [ -z "$ORIGINAL_DARK" ] || osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $ORIGINAL_DARK" >/dev/null 2>&1 || true
  [ "$KEEP_DATA" = 1 ] || [ -z "${RUN_APP:-}" ] || "$LSREGISTER" -u "$RUN_APP" >/dev/null 2>&1 || true
}

main() {
  [ "$(uname)" = Darwin ] || fail "this script runs on macOS"
  command -v node >/dev/null || fail "node is not on the PATH"
  [ -d "$APP" ] && [ -f "$APP/Contents/Info.plist" ] || fail "APP must be the built .app: build it first"
  [ "$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist" 2>/dev/null)" = "$BUNDLE" ] ||
    fail "$APP is not $BUNDLE (its Info.plist says $(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist" 2>/dev/null))"
  build_helper
  check_access

  local run_id spec name w h scale
  run_id=$(date -u +%Y-%m-%dT%H-%M-%S-000Z)
  if [ -n "${ONLY:-}" ]; then OUT=".visualice/native-probe"; rm -rf "$OUT"
  else OUT=".visualice/sites/$SITE/runs/$run_id"; fi
  mkdir -p "$OUT"
  : >"$OUT/shots.tsv"
  # The app's own output, for when it crashes: kept out of the run, which may be shared.
  mkdir -p .visualice/macos; LOG="$(pwd)/.visualice/macos/app.log"; : >"$LOG"

  # Each window size as it is shot: cut down to fit below the menu bar of the screen,
  # with the window placed a little in from its top left when there's room.
  local top sw sh fw fh x y
  read -r top sw sh <<<"$("$VCAX" screen)"
  SHOT_SIZES=()
  for spec in "${DEVICES[@]}"; do
    read -r name w h <<<"$spec"
    fw=$(( w < sw ? w : sw )) fh=$(( h < sh ? h : sh ))
    [ "$fw $fh" = "$w $h" ] ||
      echo "! $name: $w×$h is bigger than this screen ($sw×$sh below the menu bar): shooting it at $fw×$fh" >&2
    SHOT_SIZES+=("$name $fw $fh $(( sw - fw < 20 ? sw - fw : 20 )) $(( top + (sh - fh < 16 ? sh - fh : 16) ))")
  done

  trap restore EXIT
  prepare_app
  set_appearance
  for spec in "${SHOT_SIZES[@]}"; do
    read -r name w h x y <<<"$spec"
    [ -z "${ONLY_DEVICE:-}" ] || [ "$ONLY_DEVICE" = "$name" ] || continue
    DEVICE=$name W=$w H=$h WX=$x WY=$y SIZE_WARNED=""
    printf '%s: %s×%s\n' "$name" "$w" "$h" >&2
    screens
  done

  if [ -n "${ONLY:-}" ]; then
    echo "probe shots in $OUT/screenshots (not a run)" >&2
    exit 0
  fi
  make_thumbs
  # The devices in pixels at the screen's scale (2 on a Retina display), as the run has them.
  scale=$("$VCAX" scale)
  DEVICES_SPEC=$(for spec in "${SHOT_SIZES[@]}"; do read -r name w h x y <<<"$spec"
    echo "$name $(( w * scale )) $(( h * scale )) $(( scale * 160 ))"; done) DESKTOP=1 write_run "$run_id"
  ln -sfn "$run_id" ".visualice/sites/$SITE/runs/latest"
  echo "run: $OUT" >&2
  echo "view: npx -y visualice@0.3.0 serve --site=$SITE --open" >&2
}

# Smaller copies for the viewer's zoomed-out canvas and the site card: a thumbnail
# (480 px wide) and an in-between step (1024 px).
resize() { sips -s format jpeg -s formatOptions 70 --resampleWidth "$2" "$1" --out "$3" >/dev/null 2>&1; }
make_thumbs() {
  local file
  cut -f7 "$OUT/shots.tsv" | while read -r file; do
    [ -n "$file" ] || continue
    resize "$OUT/$file" 480 "$OUT/${file%.png}.thumb.jpg" || true
    resize "$OUT/$file" 1024 "$OUT/${file%.png}.mid.jpg" || true
  done
}

# crawl-map.json and viewer-data.json, from shots.tsv, in the shape visualice serve reads.
write_run() {
  RUN_ID=$1 OUT=$OUT PLATFORM=macos APP_ID=$BUNDLE SITE=$SITE TITLE=$TITLE DEVICES_SPEC="$DEVICES_SPEC" \
    ONLY_DEVICE="${ONLY_DEVICE:-}" DESKTOP="${DESKTOP:-}" node - <<'NODE'
const fs = require("fs"), path = require("path");
const env = process.env, out = env.OUT;
const devices = env.DEVICES_SPEC.trim().split("\n").map((l) => {
  const [name, w, h, dpi] = l.trim().split(/\s+/);
  const dpr = Number(dpi) / 160;
  return { name, width: Math.round(w / dpr), height: Math.round(h / dpr), dpr, mobile: env.DESKTOP !== "1", touch: env.DESKTOP !== "1" };
}).filter((d) => !env.ONLY_DEVICE || d.name === env.ONLY_DEVICE);
const slug = (u) => { // as the shell's slug, above
  const s = u.replace(/^\/+|\/+$/g, "");
  return s === "home" ? "home__p-fb365c" : s || "home";
};
// /a/b is a-b, unless another route (/a-b) has that id: then it gets a hash of its URL.
const routeId = (url) => {
  const id = slug(url).replace(/\//g, "-");
  if (!routes.some((r) => r.id === id)) return id;
  return `${id}-${require("crypto").createHash("sha1").update(url).digest("hex").slice(0, 6)}`;
};
const pngSize = (file) => {
  const b = fs.readFileSync(path.join(out, file));
  return { width: b.readUInt32BE(16), height: b.readUInt32BE(20) };
};
const routes = [], tiles = [];
let shots = 0, failed = 0;
const failures = [];
for (const line of fs.readFileSync(path.join(out, "shots.tsv"), "utf8").split("\n")) {
  if (!line) continue;
  const [url, title, id, kind, label, device, file, error] = line.split("\t");
  let route = routes.find((r) => r.url === url);
  if (!route) {
    route = { id: routeId(url), url, title, depth: 0, states: [] };
    routes.push(route);
  }
  let state = route.states.find((s) => s.id === id);
  if (!state) {
    state = { id, kind, label, recipe: [], source: "authored", shots: {} };
    route.states.push(state);
  }
  const extra = (suffix) => {
    const f = file.replace(/\.png$/, suffix);
    return fs.existsSync(path.join(out, f)) ? f : undefined;
  };
  const ref = file
    ? { full: file, thumb: extra(".thumb.jpg"), mid: extra(".mid.jpg"), ...pngSize(file) }
    : { error: error || "capture failed" };
  state.shots[device] = ref;
  if (ref.error) { failed++; failures.push({ route: url, state: id, device, error: ref.error }); }
  else shots++;
  // A failed shot's placeholder is the size the device's screen would have been.
  const d = devices.find((x) => x.name === device);
  tiles.push({
    id: `${route.id}__${id}__${device}`, routeId: route.id, routeUrl: url, routePath: slug(url),
    stateId: id, stateLabel: label, stateKind: kind, device,
    ...(ref.error && d ? { width: d.width * d.dpr, height: d.height * d.dpr } : {}), ...ref,
  });
}
const now = new Date().toISOString();
const site = {
  baseUrl: `${env.PLATFORM}-app://${env.APP_ID}`, origin: `${env.PLATFORM}-app://${env.APP_ID}`,
  title: env.TITLE, framework: env.PLATFORM, runId: env.RUN_ID, generatedAt: now,
};
const states = routes.reduce((n, r) => n + r.states.length, 0);
const manifest = {
  version: 1, site, devices, routes,
  stats: { routes: routes.length, states, shots, failed, complete: failed === 0, durationMs: 0, failures },
};
const viewer = {
  site, devices, tiles, failed,
  groups: routes.map((r) => ({ path: slug(r.url), routeId: r.id, title: r.title })),
};
fs.writeFileSync(path.join(out, "crawl-map.json"), JSON.stringify(manifest, null, 2));
fs.writeFileSync(path.join(out, "viewer-data.json"), JSON.stringify(viewer, null, 2));
console.error(`${shots} shots, ${failed} failed, ${routes.length} screens, ${states} states`);
NODE
}

# The helper's source, built by build_helper (bash never runs it).
: <<'VCAX_SWIFT'
// vcax: the accessibility and window helper of visualice.macos.sh. Built once with swiftc
// into .visualice/bin/. Every command takes the app's PID; output is plain text.
import AppKit
import ApplicationServices

func die(_ m: String, _ code: Int32 = 1) -> Never {
  FileHandle.standardError.write((m + "\n").data(using: .utf8)!)
  exit(code)
}
func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
  var v: AnyObject?
  return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}
func str(_ e: AXUIElement, _ name: String) -> String {
  guard let v = attr(e, name) else { return "" }
  if let s = v as? String { return s }
  if let n = v as? NSNumber { return n.stringValue }
  return ""
}
func role(_ e: AXUIElement) -> String { str(e, kAXRoleAttribute) }
func kids(_ e: AXUIElement) -> [AXUIElement] { (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }
func frame(_ e: AXUIElement) -> CGRect {
  var p = CGPoint.zero, s = CGSize.zero
  if let v = attr(e, kAXPositionAttribute) { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
  if let v = attr(e, kAXSizeAttribute) { AXValueGetValue(v as! AXValue, .cgSize, &s) }
  return CGRect(origin: p, size: s)
}
func actions(_ e: AXUIElement) -> [String] {
  var a: CFArray?
  AXUIElementCopyActionNames(e, &a)
  return (a as? [String]) ?? []
}
func enabled(_ e: AXUIElement) -> Bool { (attr(e, kAXEnabledAttribute) as? Bool) ?? true }
func rect(_ r: CGRect) -> String { "\(Int(r.minX)) \(Int(r.minY)) \(Int(r.width)) \(Int(r.height))" }

// Matching, as the iOS script's: ignoring case and the kind of apostrophe, quote and
// ellipsis; as a whole, one line, or one ", " part. An id matches only as a whole.
func norm(_ s: String) -> String {
  s.lowercased()
    .replacingOccurrences(of: "\u{2018}", with: "'").replacingOccurrences(of: "\u{2019}", with: "'")
    .replacingOccurrences(of: "\u{201C}", with: "\"").replacingOccurrences(of: "\u{201D}", with: "\"")
    .replacingOccurrences(of: "\u{2026}", with: "...")
}
func matches(_ v: String, _ want: String, whole: Bool) -> Bool {
  if v.isEmpty { return false }
  let v = norm(v), w = norm(want)
  if v == w { return true }
  if whole { return false }
  return v.components(separatedBy: "\n").contains(w) || v.components(separatedBy: ", ").contains(w)
}
let textRoles: Set<String> = ["AXStaticText", "AXGroup", "AXImage", "AXCell", "AXHeading", "AXUnknown"]
let fieldRoles: Set<String> = ["AXTextField", "AXTextArea", "AXSecureTextField", "AXComboBox", "AXSearchField"]
func labelOf(_ e: AXUIElement) -> [String] {
  var l = [str(e, kAXTitleAttribute), str(e, kAXDescriptionAttribute), str(e, "AXPlaceholderValue")]
  if role(e) == "AXStaticText" { l.append(str(e, kAXValueAttribute)) }
  return l.filter { !$0.isEmpty }
}
func hit(_ e: AXUIElement, _ by: String, _ want: String) -> Bool {
  switch by {
  case "label": return labelOf(e).contains { matches($0, want, whole: false) }
  case "id": return matches(str(e, "AXIdentifier"), want, whole: true)
  case "value": return !fieldRoles.contains(role(e)) ? matches(str(e, kAXValueAttribute), want, whole: false)
    : matches(str(e, kAXValueAttribute), want, whole: true)
  default: die("\(by) is not label, id, value or field", 2)
  }
}

// Everything on screen of the app: its windows (front first) and any menu it has open,
// not the menu bar (open that with `menu`).
var parent: [CFHashCode: AXUIElement] = [:]
func all(_ root: AXUIElement) -> [AXUIElement] {
  var out: [AXUIElement] = []
  func go(_ e: AXUIElement, _ depth: Int) {
    out.append(e)
    if depth > 60 { return }
    for c in kids(e) { parent[CFHash(c)] = e; go(c, depth + 1) }
  }
  go(root, 0)
  return out
}
func roots(_ app: AXUIElement) -> [AXUIElement] {
  var r = (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
  r += kids(app).filter { role($0) == "AXMenu" }
  return r
}
func everything(_ app: AXUIElement) -> [AXUIElement] { roots(app).flatMap(all) }
func find(_ app: AXUIElement, _ by: String, _ want: String) -> AXUIElement? {
  let els = everything(app)
  if by == "field" {
    let f = els.filter { fieldRoles.contains(role($0)) }
    guard let n = Int(want), n >= 1, n <= f.count else { return nil }
    return f[n - 1]
  }
  // A window matches by its title only when nothing in it does: pressing a window
  // clicks its middle.
  var hits = els.filter { hit($0, by, want) }
  let inside = hits.filter { role($0) != "AXWindow" }
  if !inside.isEmpty { hits = inside }
  let on = hits.filter(enabled)
  return on.first { !textRoles.contains(role($0)) } ?? on.first ?? hits.first
}

// Pressing without the mouse: the element's own action, or the nearest one above it that
// has one (a text in a row selects the row).
func press(_ app: AXUIElement, _ e: AXUIElement) -> String {
  var cur: AXUIElement? = e
  while let c = cur {
    let r = role(c)
    if r == "AXRow" || r == "AXOutlineRow" {
      if AXUIElementSetAttributeValue(c, kAXSelectedAttribute as CFString, kCFBooleanTrue) == .success { return "selected row" }
    }
    if fieldRoles.contains(r) {
      AXUIElementSetAttributeValue(c, kAXFocusedAttribute as CFString, kCFBooleanTrue)
      return "focused \(r)"
    }
    let a = actions(c)
    if a.contains(kAXPressAction as String) && !textRoles.contains(r) {
      // A pop-up button or menu runs its menu inside the call: don't wait for it to close.
      AXUIElementSetMessagingTimeout(app, 1.5)
      let err = AXUIElementPerformAction(c, kAXPressAction as CFString)
      if err == .success || err == .cannotComplete { return "pressed \(r)" }
      die("could not press the \(r) (AX error \(err.rawValue))")
    }
    cur = parent[CFHash(c)]
  }
  // Nothing pressable: a click in its middle.
  let f = frame(e)
  click(CGPoint(x: f.midX, y: f.midY))
  return "clicked \(role(e))"
}

func click(_ p: CGPoint) {
  let src = CGEventSource(stateID: .hidSystemState)
  for t in [CGEventType.leftMouseDown, .leftMouseUp] {
    CGEvent(mouseEventSource: src, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    usleep(30_000)
  }
}

// Keys go to the app's process only, so nothing lands in another app.
let keyCodes: [String: CGKeyCode] = [
  "return": 36, "enter": 76, "tab": 48, "space": 49, "backspace": 51, "delete": 117, "escape": 53,
  "left": 123, "right": 124, "down": 125, "up": 126, "home": 115, "end": 119, "pageup": 116, "pagedown": 121,
  "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13,
  "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25,
  "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35, "l": 37, "j": 38,
  "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, "`": 50,
  "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
]
func sendKey(_ pid: pid_t, _ code: CGKeyCode, _ flags: CGEventFlags) {
  let src = CGEventSource(stateID: .hidSystemState)
  for down in [true, false] {
    let ev = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)!
    ev.flags = flags
    ev.postToPid(pid)
    usleep(20_000)
  }
}
func shortcut(_ pid: pid_t, _ combo: String) {
  var parts = combo.lowercased().components(separatedBy: "+")
  // "cmd+shift+=" and "cmd++" both mean the = key
  if combo.hasSuffix("++") { parts = Array(parts.dropLast(2)) + ["="] }
  guard let keyName = parts.last, let code = keyCodes[keyName] else { die("no key \(combo)", 2) }
  var flags = CGEventFlags()
  for m in parts.dropLast() {
    switch m {
    case "cmd", "command": flags.insert(.maskCommand)
    case "shift": flags.insert(.maskShift)
    case "alt", "opt", "option": flags.insert(.maskAlternate)
    case "ctrl", "control": flags.insert(.maskControl)
    default: die("\(m) is not cmd, shift, alt or ctrl", 2)
    }
  }
  sendKey(pid, code, flags)
}
func typeText(_ pid: pid_t, _ text: String) {
  let src = CGEventSource(stateID: .hidSystemState)
  for ch in text.utf16 {
    var c = ch
    for down in [true, false] {
      let ev = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)!
      ev.keyboardSetUnicodeString(stringLength: 1, unicodeString: &c)
      ev.postToPid(pid)
    }
    usleep(15_000)
  }
}

// The window to shoot: the focused one (a Settings window over the main one), else the
// largest. Printed as "<window id> <x> <y> <w> <h> <scale>".
func cgWindows(_ pid: pid_t, onScreen: Bool) -> [[String: Any]] {
  let opts: CGWindowListOption = onScreen ? [.optionOnScreenOnly, .excludeDesktopElements] : [.optionAll]
  return ((CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]]) ?? [])
    .filter { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid }
}
func bounds(_ w: [String: Any]) -> CGRect { CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary) ?? .zero }
func layer(_ w: [String: Any]) -> Int { (w[kCGWindowLayer as String] as? Int) ?? 0 }
func mainWindow(_ app: AXUIElement, _ pid: pid_t) -> [String: Any]? {
  // An app launched from a shell isn't active yet, and its window may not be on screen
  // until it is: then take its off-screen windows.
  let isNormal = { (w: [String: Any]) in layer(w) == 0 && bounds(w).height > 60 }
  var normal = cgWindows(pid, onScreen: true).filter(isNormal)
  if normal.isEmpty { normal = cgWindows(pid, onScreen: false).filter(isNormal) }
  if let fw = attr(app, kAXFocusedWindowAttribute) {
    let ff = frame(fw as! AXUIElement)
    if let m = normal.first(where: { bounds($0) == ff }) { return m }
  }
  return normal.max { bounds($0).width * bounds($0).height < bounds($1).width * bounds($1).height }
}
func screenScale(_ r: CGRect) -> CGFloat {
  let top = NSScreen.screens.first?.frame.height ?? 0
  let flipped = CGRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
  return (NSScreen.screens.first { $0.frame.intersects(flipped) } ?? NSScreen.main)?.backingScaleFactor ?? 1
}

// An indented outline of what's on screen, for writing a screen's steps.
func tree(_ app: AXUIElement) {
  func go(_ e: AXUIElement, _ depth: Int) {
    let r = role(e), labels = labelOf(e).filter { !(r == "AXStaticText" && $0 == str(e, kAXValueAttribute) && labelOf(e).count > 1) }
    var line = String(repeating: "  ", count: depth) + r.replacingOccurrences(of: "AX", with: "")
    if let l = labels.first { line += " \"\(l.replacingOccurrences(of: "\n", with: " / "))\"" }
    let id = str(e, "AXIdentifier")
    if !id.isEmpty && !id.contains("SwiftUI.") { line += " id=\(id)" }
    let v = str(e, kAXValueAttribute)
    if !v.isEmpty && r != "AXStaticText" && v.count < 80 { line += " value=\"\(v)\"" }
    if !enabled(e) { line += " (disabled)" }
    print(line)
    if depth < 60 { for c in kids(e) { go(c, depth + 1) } }
  }
  for r in roots(app) { go(r, 0) }
}

let args = CommandLine.arguments
guard args.count >= 2 else { die("usage: vcax <command> <pid> ...", 2) }
if args[1] == "check" {
  // exit 3: no Accessibility; exit 4: no Screen Recording
  if !AXIsProcessTrusted() {
    AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    exit(3)
  }
  if !CGPreflightScreenCaptureAccess() { CGRequestScreenCaptureAccess(); exit(4) }
  exit(0)
}
if args[1] == "scale" {  // the main screen's scale: 2 on a Retina display
  print(Int(NSScreen.screens.first?.backingScaleFactor ?? 1))
  exit(0)
}
if args[1] == "screen" {  // the main screen below its menu bar: "<menu bar height> <w> <h>"
  guard let s = NSScreen.screens.first else { die("no screen") }
  let top = Int(s.frame.maxY - s.visibleFrame.maxY)
  print("\(top) \(Int(s.frame.width)) \(Int(s.frame.height) - top)")
  exit(0)
}
guard args.count >= 3, let pid = pid_t(args[2]) else { die("usage: vcax <command> <pid> ...", 2) }
let app = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(app, 5)
func arg(_ i: Int) -> String {
  if i >= args.count { die("\(args[1]): missing argument", 2) }
  return args[i]
}

switch args[1] {
case "window":
  guard let w = mainWindow(app, pid) else { exit(1) }
  print("\(w[kCGWindowNumber as String]!) \(rect(bounds(w))) \(screenScale(bounds(w)))")
case "overlays":  // menus and popovers over the main window: their union with it, or nothing.
  // Only those touching it: a floating panel elsewhere would widen the shot to whatever
  // lies between.
  guard let w = mainWindow(app, pid) else { exit(1) }
  let main = bounds(w), near = main.insetBy(dx: -8, dy: -8)
  let over = cgWindows(pid, onScreen: true).filter { layer($0) > 0 && layer($0) < 1000 && bounds($0).height > 4 && !(bounds($0).minY == 0 && bounds($0).height < 40) && bounds($0).intersects(near) }
  if !over.isEmpty { print(rect(over.map(bounds).reduce(main) { $0.union($1) })) }
case "size":  // size <pid> <w> <h> <x> <y>: the focused window; prints the size it took
  guard let fw = attr(app, kAXFocusedWindowAttribute) ?? (attr(app, kAXWindowsAttribute) as? [AXUIElement])?.first else { die("no window") }
  let w = fw as! AXUIElement
  var p = CGPoint(x: Double(arg(5))!, y: Double(arg(6))!), s = CGSize(width: Double(arg(3))!, height: Double(arg(4))!)
  AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &p)!)
  AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &s)!)
  let f = frame(w)
  print("\(Int(f.width)) \(Int(f.height))")
case "front":  // exit 0 when the app is in front (bring it there with `open -a`: an
  // activation from here is refused, macOS 14+ only lets the front app hand over focus)
  exit(NSWorkspace.shared.frontmostApplication?.processIdentifier == pid ? 0 : 1)
case "find":  // find <pid> <by> <want>: prints "<role> <x> <y> <w> <h>", exit 1 if nothing
  guard let e = find(app, arg(3), arg(4)) else { exit(1) }
  print("\(role(e)) \(rect(frame(e)))")
case "press":
  guard let e = find(app, arg(3), arg(4)) else { die("nothing with \(arg(3)) \"\(arg(4))\" on screen") }
  print(press(app, e))
case "showmenu":  // its context menu
  guard let e = find(app, arg(3), arg(4)) else { die("nothing with \(arg(3)) \"\(arg(4))\" on screen") }
  AXUIElementSetMessagingTimeout(app, 1.5)
  let err = AXUIElementPerformAction(e, kAXShowMenuAction as CFString)
  if err != .success && err != .cannotComplete { die("\(role(e)) has no context menu (AX error \(err.rawValue))") }
case "menu":  // menu <pid> <top> <item> [<sub item>]: a menu bar item
  guard let bar = attr(app, kAXMenuBarAttribute) else { die("the app has no menu bar") }
  var cur = bar as! AXUIElement
  for name in args[3...] {
    var found: AXUIElement?
    var q = kids(cur)
    while !q.isEmpty && found == nil {
      let e = q.removeFirst()
      if ["AXMenuBarItem", "AXMenuItem"].contains(role(e)) && matches(str(e, kAXTitleAttribute), name, whole: true) { found = e }
      else if role(e) == "AXMenu" { q += kids(e) }
    }
    guard let f = found else { die("no menu item \"\(name)\"") }
    cur = f
  }
  if !enabled(cur) { die("the menu item \"\(args.last!)\" is disabled") }
  AXUIElementSetMessagingTimeout(app, 1.5)
  let err = AXUIElementPerformAction(cur, kAXPressAction as CFString)
  if err != .success && err != .cannotComplete { die("could not choose the menu item (AX error \(err.rawValue))") }
case "raise":  // raise <pid> <title>: make that window the front one
  let ws = (attr(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
  guard let w = ws.first(where: { matches(str($0, kAXTitleAttribute), arg(3), whole: true) }) else { exit(1) }
  AXUIElementSetAttributeValue(w, kAXMainAttribute as CFString, kCFBooleanTrue)
  AXUIElementSetAttributeValue(app, kAXFocusedWindowAttribute as CFString, w)
  AXUIElementPerformAction(w, kAXRaiseAction as CFString)
case "setvalue":  // setvalue <pid> <text>: the focused field's whole value
  guard let f = attr(app, kAXFocusedUIElementAttribute) else { die("no field has focus") }
  if AXUIElementSetAttributeValue(f as! AXUIElement, kAXValueAttribute as CFString, arg(3) as CFString) != .success { die("the focused element takes no text") }
case "type": typeText(pid, arg(3))
case "key":
  guard let c = keyCodes[arg(3).lowercased()] else { die("no key \(arg(3))", 2) }
  sendKey(pid, c, [])
case "shortcut": shortcut(pid, arg(3))
case "click":  // click <pid> <x> <y>: screen points; moves the mouse
  click(CGPoint(x: Double(arg(3))!, y: Double(arg(4))!))
case "scroll":  // scroll <pid> <up|down|left|right> [<label>]: the first scroll area, or the one holding <label>
  let els = everything(app)
  var area = els.first { role($0) == "AXScrollArea" && !kids($0).contains { role($0) == "AXOutline" && str($0, kAXDescriptionAttribute) == "Sidebar" } }
  if args.count > 4, let e = find(app, "label", args[4]) {
    var c: AXUIElement? = e
    while let x = c, role(x) != "AXScrollArea" { c = parent[CFHash(x)] }
    area = c ?? area
  }
  guard let a = area else { die("nothing scrolls on screen") }
  let dir = arg(3)
  let barName = (dir == "up" || dir == "down") ? kAXVerticalScrollBarAttribute : kAXHorizontalScrollBarAttribute
  if let bar = attr(a, barName), let v = attr(bar as! AXUIElement, kAXValueAttribute) as? Double {
    let next = (dir == "down" || dir == "right") ? min(1, v + 0.34) : max(0, v - 0.34)
    if AXUIElementSetAttributeValue(bar as! AXUIElement, kAXValueAttribute as CFString, next as CFNumber) == .success { break }
  }
  // No scroll bar to set (overlay scrollers): wheel events over the area's middle.
  let f = frame(a), dy: Int32 = dir == "down" ? -8 : dir == "up" ? 8 : 0, dx: Int32 = dir == "right" ? -8 : dir == "left" ? 8 : 0
  CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: f.midX, y: f.midY), mouseButton: .left)?.post(tap: .cghidEventTap)
  for _ in 0..<6 {
    CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0)?.post(tap: .cghidEventTap)
    usleep(20_000)
  }
case "tree": tree(app)
default: die("unknown command \(args[1])", 2)
}
VCAX_SWIFT

main "$@"
