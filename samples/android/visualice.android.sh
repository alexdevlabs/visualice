#!/usr/bin/env bash
# visualice-native: every screen of an Android app, shot on each device size into a
# visualice run. Written by an agent following the visualice-native skill; rerun it
# with `bash visualice.android.sh` to reshoot without the agent.
#
#   bash visualice.android.sh                  shoot everything into a new run
#   ONLY=/settings bash visualice.android.sh   shoot one screen into .visualice/native-probe/
#   ONLY_DEVICE=phone bash visualice.android.sh  one device only (with ONLY, or alone)
#
# Then view it: npx -y visualice@0.3.0 serve --site=<SITE below> --open
#
# Needs adb with one device or emulator attached (ANDROID_SERIAL picks one of several),
# and node (for writing the run's JSON). Everything it changes on the device (screen
# size, animations, the status bar, the navigation mode) is put back when it ends.
set -euo pipefail

# ---- The app -----------------------------------------------------------------
PKG="com.visualice.thirdpour"  # applicationId of the build being shot
APK="thirdpour.apk"            # a debug APK to install first; empty = already installed
SITE="$PKG"                    # folder under .visualice/sites/, and the viewer's site name
TITLE="Third Pour (Android)"   # shown in the viewer
KEEP_DATA=0                    # 1 = don't clear the app's data before each screen (signed in)

# Device sizes: "<name> <width px> <height px> <density dpi>". A phone and a tablet by
# default; the viewer shows a column per device.
DEVICES=(
  "phone 1080 2400 420"
  "tablet 1600 2560 320"
)

# Runs before every screen, after the data is cleared: grant permissions so their
# dialogs don't cover the screen, seed a signed-in session, and so on.
before_each() {
  : # adb_ shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS
}

# ---- The screens ---------------------------------------------------------------
# One function per state: how to get there from a cold start. Helpers:
#   open_link <uri>        open a deep link in the app
#   open_app               start the launcher activity
#   open_activity <.Name>  start an exported activity directly
#   tap <text|desc|id> <value>   tap the element whose text / content-desc / resource-id
#                          matches (case-insensitive, whole label or one line of it);
#                          waits for it to appear
#   tap field <n>          tap the nth text field on screen (fields with no label)
#   type_text <text>       type into the focused field
#   key <BACK|ENTER|...>   press a key
#   wait_for <text|desc|id|field> <value>   wait until the element is on screen
#   tap_at <x%> <y%>       tap a point in percent of the screen (decimals work), for what has no label
#   swipe <up|down|left|right>   scroll that way (down shows what is below)
#   pause <seconds>
# $DEVICE is the device being shot (its name in DEVICES), for a screen reached a
# different way on a tablet:
#   if [ "$DEVICE" = tablet ]; then tap desc "Open navigation drawer"; fi
# Sign in types into the form (an empty field's hint is its text); the app then stays
# signed in for the links that follow (the flag is in its preferences).
sign_in()         { open_app; tap text "Email"; type_text "mara@example.com"
                    tap text "Password"; type_text "espresso"; tap text "Sign in"; wait_for text "Brews"; }
sign_in_page()    { open_app; wait_for text "Email"; }
sign_in_missing() { sign_in_page; tap text "Sign in"; wait_for text "Enter your email"; }
brews()           { sign_in; }
brews_sort()      { brews; tap desc "Sort"; wait_for text "Rating"; }
brews_new()       { brews; tap desc "New brew"; wait_for text "Method"; }
brew()            { sign_in; open_link "thirdpour://brews/1"; wait_for text "Tasting notes"; }
brew_more()       { brew; tap desc "More options"; wait_for text "Duplicate"; }
brew_delete()     { brew_more; tap text "Delete"; wait_for text "Delete this brew?"; }
saved()           { sign_in; tap text "Saved"; wait_for text "Nothing saved yet"; }
profile()         { sign_in; tap text "Profile"; wait_for text "mara@example.com"; }
# An EditText error popup is not in the UI dump: pause, and check the shot by eye.
profile_empty()   { profile; tap text "Save"; pause 1; }
settings()        { sign_in; open_link "thirdpour://settings"; wait_for text "Notifications"; }
sign_out()        { settings; tap text "Sign out"; wait_for text "Sign out?"; }
# About has no link and isn't exported: tap through from Settings.
about()           { settings; tap text "About"; wait_for text "Third Pour 1.0"; }

# route <url> <title>, then a `state <id> <kind> <label> <function>` line per state.
# Kinds: default, modal, menu, drawer, tab, popover, toast, validation, other.
screens() {
  route /sign-in "Sign in"
  state default default "Sign in" sign_in_page
  state missing validation "Missing email and password" sign_in_missing
  route /brews "Brews"
  state default default "Brews" brews
  state sort menu "Sort menu" brews_sort
  state new-brew modal "New brew sheet" brews_new
  route /brews/1 "Guji Natural"
  state default default "Guji Natural" brew
  state more menu "More menu" brew_more
  state delete modal "Delete this brew? dialog" brew_delete
  route /saved "Saved"
  state default default "Nothing saved yet" saved
  route /profile "Profile"
  state default default "Profile" profile
  state empty-name validation "Empty name error" profile_empty
  route /settings "Settings"
  state default default "Settings" settings
  state sign-out-dialog modal "Sign out? dialog" sign_out
  route /settings/about "About"
  state default default "About" about
}

# ---- The machinery (no need to edit below) ----------------------------------------
adb_() { adb ${ANDROID_SERIAL:+-s "$ANDROID_SERIAL"} "$@"; }
fail() { echo "$*" >&2; exit 1; }
sh_() { adb_ shell "$@" </dev/null; }

# Run a command, giving up after <seconds>: a wedged device must not hang the run.
with_timeout() {
  local secs=$1 pid watcher rc
  shift
  "$@" &
  pid=$!
  ( sleep "$secs"; kill "$pid" 2>/dev/null ) >/dev/null 2>&1 &
  watcher=$!
  wait "$pid" && rc=0 || rc=$?
  kill "$watcher" 2>/dev/null || true
  return $rc
}
# Start an activity and wait until the app's window has focus (not just a splash
# screen the system drew for it).
start_() { # start_ <what, for errors> <am start args...>
  local what=$1 n
  shift
  with_timeout 20 sh_ am start -W "$@" | grep -q "Status: ok" || fail "$what did not open"
  for n in $(seq 1 30); do
    sh_ dumpsys window | grep -E "mCurrentFocus=.*$PKG" >/dev/null && return 0
    sleep 0.5
  done
  fail "$what opened, but the app never came to the front (a system dialog in the way?)"
}
open_link() { start_ "deep link $1" -a android.intent.action.VIEW -d "'$1'" "$PKG"; }
open_app() {
  local act
  act=$(sh_ cmd package resolve-activity --brief -c android.intent.category.LAUNCHER "$PKG" | tr -d '\r' | tail -1)
  [[ "$act" == */* ]] || fail "no launcher activity in $PKG"
  start_ "$act" -n "$act"
}
open_activity() { start_ "$1 (is it exported?)" -n "$PKG/$1"; }
key() { sh_ input keyevent "KEYCODE_$1"; }
pause() { sleep "$1"; }
type_text() {
  local t
  t=$(printf '%s' "$1" | sed -e 's/ /%s/g' -e "s/[\\\\'\"()&|;<>*?\`\$!#]/\\\\&/g")
  sh_ input text "$t"
}

# Bounds "x1 y1 x2 y2" of the element whose attribute matches, from a UI dump: the
# first clickable match, else the first match. A label matches as a whole or as one
# of its lines (Flutter and others merge a widget's texts into one, "Settings\nTab 3
# of 3"). `field <n>` is the nth text field on screen, for fields with no label.
find_el() {
  local attr=$1 want=$2
  case "$attr" in text) attr=text ;; desc) attr=content-desc ;; id) attr=resource-id ;; field) ;; *) fail "tap: $attr is not text, desc, id or field" ;; esac
  adb_ exec-out uiautomator dump /dev/tty 2>/dev/null | tr '<' '\n' | awk -v attr="$attr" -v want="$want" '
    function val(name,   k, i, rest) {
      k = " " name "=\""; i = index($0, k); if (!i) return ""
      rest = substr($0, i + length(k)); return substr(rest, 1, index(rest, "\"") - 1)
    }
    function unxml(s) {
      gsub(/&#10;/, "\n", s); gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s); gsub(/&quot;/, "\"", s)
      gsub(/&apos;|&#39;/, "\047", s); return amp(s)
    }
    function amp(s,   i, out) { # &amp; → &, without gsub (awks read "&" in its replacement differently)
      while ((i = index(s, "&amp;")) > 0) { out = out substr(s, 1, i); s = substr(s, i + 5) }
      return out s
    }
    function matches(v,   n, k, lines) {
      v = tolower(unxml(v)); if (v == want) return 1
      if (attr == "resource-id") return substr(v, length(v) - length(want) - 3) == ":id/" want
      n = split(v, lines, "\n"); for (k = 1; k <= n && n > 1; k++) if (lines[k] == want) return 1
      return 0
    }
    BEGIN { want = tolower(want) }
    /^node / {
      b = val("bounds"); gsub(/[^0-9]+/, " ", b); if (b !~ /[0-9]/) next
      if (attr == "field") {
        if (val("class") == "android.widget.EditText" && ++seen == want + 0) { print b; done = 1; exit }
        next
      }
      if (!matches(val(attr))) next
      if (val("clickable") == "true") { print b; done = 1; exit }
      if (first == "") first = b
    }
    END { if (!done && first != "") print first }'
}
wait_for() {
  local b="" n
  for n in 1 2 3 4 5 6 7 8; do
    b=$(find_el "$1" "$2"); [ -n "$b" ] && { echo "$b"; return 0; }
    sleep 0.5
  done
  fail "nothing with $1 \"$2\" on screen"
}
tap() {
  local b; b=$(wait_for "$1" "$2") || exit 1
  set -- $b
  sh_ input tap $(( ($1 + $3) / 2 )) $(( ($2 + $4) / 2 ))
}

# A point in percent of the current device's screen, so one line works on every size.
# n percent of a size, as whole pixels or points (n may have decimals: 7.5).
pct() { awk -v s="$1" -v n="$2" 'BEGIN { printf "%d", s * n / 100 }'; }
tap_at() { sh_ input tap "$(pct "$W" "$1")" "$(pct "$H" "$2")"; }
swipe() { # swipe <up|down|left|right>: scroll that way (down shows what is below)
  local cx=$(( W / 2 )) cy=$(( H / 2 )) dx=$(( W / 3 )) dy=$(( H / 3 ))
  case "$1" in
    down) sh_ input swipe $cx $(( cy + dy )) $cx $(( cy - dy )) 300 ;;
    up) sh_ input swipe $cx $(( cy - dy )) $cx $(( cy + dy )) 300 ;;
    right) sh_ input swipe $(( cx + dx )) $cy $(( cx - dx )) $cy 300 ;;
    left) sh_ input swipe $(( cx - dx )) $cy $(( cx + dx )) $cy 300 ;;
    *) fail "swipe: $1 is not up, down, left or right" ;;
  esac
}

# Wait until two screen grabs in a row are identical: animations and loading done.
settle() {
  local a b n
  a=$(adb_ exec-out screencap | cksum)
  for n in 1 2 3 4 5 6 7 8 9 10; do
    sleep 0.4
    b=$(adb_ exec-out screencap | cksum)
    [ "$a" = "$b" ] && return 0
    a=$b
  done
  echo "  ! screen still changing after 4s; shooting anyway" >&2
}

fresh() {
  sh_ am force-stop "$PKG"
  [ "$KEEP_DATA" = 1 ] || sh_ pm clear "$PKG" >/dev/null
  before_each
}

ROUTE_URL="" ROUTE_TITLE=""
route() { ROUTE_URL=$1 ROUTE_TITLE=$2; }
# A route's folder. / is "home", so /home gets another name (the one a crawl gives it).
slug() {
  local s=${1#/}; s=${s%/}
  case "$s" in "") echo home ;; home) echo home__p-fb365c ;; *) echo "$s" ;; esac
}

# A state's function, in a subshell. Any step that fails fails the state: run it as
# `set +e; out=$(run_state f); rc=$?`, never in an `if` or with `||`, where bash would
# ignore the `set -e`.
run_state() { set -e; "$1" 2>&1; }

state() {
  local id=$1 kind=$2 label=$3 fn=$4 rslug file out rc ok=0
  [ -z "${ONLY:-}" ] || [ "$ONLY" = "$ROUTE_URL" ] || return 0
  rslug=$(slug "$ROUTE_URL")
  file="screenshots/$rslug/$id/$DEVICE.png"
  mkdir -p "$OUT/$(dirname "$file")"
  printf '  %s %s on %s… ' "$ROUTE_URL" "$id" "$DEVICE" >&2
  # A failed state gets one more try from a fresh start before it counts as failed.
  fresh
  set +e; out=$(run_state "$fn"); rc=$?; set -e
  if [ "$rc" != 0 ]; then
    printf 'retrying… ' >&2
    fresh
    set +e; out=$(run_state "$fn"); rc=$?; set -e
  fi
  [ "$rc" != 0 ] || ok=1
  if [ "$ok" = 1 ]; then
    settle
    adb_ exec-out screencap -p >"$OUT/$file"
    printf 'ok\n' >&2
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t\n' "$ROUTE_URL" "$ROUTE_TITLE" "$id" "$kind" "$label" "$DEVICE" "$file" >>"$OUT/shots.tsv"
  else
    out=${out//$'\t'/ }; out=${out##*$'\n'}
    [ -n "$out" ] || out="a step of $fn failed without a message"
    printf 'FAILED: %s\n' "$out" >&2
    printf '%s\t%s\t%s\t%s\t%s\t%s\t\t%s\n' "$ROUTE_URL" "$ROUTE_TITLE" "$id" "$kind" "$label" "$DEVICE" "$out" >>"$OUT/shots.tsv"
  fi
}

# Device state to put back afterwards. The screen's size and density are "reset" when the
# device had no override of its own (a phone's Display size setting is one), and "" until
# they have been read.
SIZE_WAS="" DENSITY_WAS="" DEMO_WAS=""
ANIM_KEYS=(window_animation_scale transition_animation_scale animator_duration_scale)
ANIM_WAS=()
GESTURAL=com.android.internal.systemui.navbar.gestural
NAV_WAS="" # the navigation overlay that was on ("none" for the default), if we switched
demo() { sh_ am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
override_of() { # override_of <size|density>: the override in force, or "reset"
  local v
  v=$(sh_ wm "$1" | tr -d '\r' | sed -n "s/^Override $1: //p") || return 1
  echo "${v:-reset}"
}
# put_back <global setting> <value it had>: "null" is a setting that wasn't there.
put_back() {
  if [ "$2" = null ]; then sh_ settings delete global "$1" >/dev/null || true
  else sh_ settings put global "$1" "$2" || true; fi
}
setup_device() {
  local k overlays n
  SIZE_WAS=$(override_of size)
  DENSITY_WAS=$(override_of density)
  for k in "${ANIM_KEYS[@]}"; do
    ANIM_WAS+=("$(sh_ settings get global "$k" | tr -d '\r')")
    sh_ settings put global "$k" 0
  done
  DEMO_WAS=$(sh_ settings get global sysui_demo_allowed | tr -d '\r')
  sh_ settings put global sysui_demo_allowed 1
  # Gesture navigation: no back/home/recents buttons in the shots, and on tablet sizes
  # no buttons in the taskbar (its app icons stay: that's the launcher's).
  overlays=$(sh_ cmd overlay list 2>/dev/null | tr -d '\r' || true)
  if grep -q " $GESTURAL\$" <<<"$overlays" && ! grep -q "^\[x\] $GESTURAL\$" <<<"$overlays"; then
    NAV_WAS=$(grep -o '^\[x\] com\.android\.internal\.systemui\.navbar\.[a-z_]*' <<<"$overlays" | head -1 | cut -c5- || true)
    NAV_WAS=${NAV_WAS:-none}
    sh_ cmd overlay enable-exclusive --category "$GESTURAL"
    for n in $(seq 1 20); do
      [ "$(sh_ settings get secure navigation_mode | tr -d '\r')" = 2 ] && break
      sleep 0.5
    done
  fi
}
# A tidy status bar: 12:00, full battery and signal, no notification icons. Again after
# every size change: a new density restarts the status bar, which drops demo mode.
tidy_status_bar() {
  demo enter
  demo clock -e hhmm 1200
  demo battery -e level 100 -e plugged false
  demo network -e wifi show -e level 4
  demo network -e mobile show -e level 4 -e datatype none
  demo notifications -e visible false
}
restore_device() {
  local i
  [ -z "$SIZE_WAS" ] || sh_ wm size "$SIZE_WAS" || true
  [ -z "$DENSITY_WAS" ] || sh_ wm density "$DENSITY_WAS" || true
  for i in "${!ANIM_WAS[@]}"; do put_back "${ANIM_KEYS[$i]}" "${ANIM_WAS[$i]}"; done
  demo exit || true
  [ -z "$DEMO_WAS" ] || put_back sysui_demo_allowed "$DEMO_WAS"
  case "$NAV_WAS" in
    "") ;;
    none) sh_ cmd overlay disable "$GESTURAL" || true ;;
    *) sh_ cmd overlay enable-exclusive --category "$NAV_WAS" || true ;;
  esac
}

main() {
  command -v adb >/dev/null || fail "adb is not on the PATH (Android SDK platform-tools)"
  command -v node >/dev/null || fail "node is not on the PATH"
  [ "$(adb_ get-state 2>/dev/null)" = device ] || fail "no Android device or emulator attached (adb devices)"
  if [ -n "$APK" ]; then
    local res; res=$(adb_ install -r "$APK" 2>&1) || {
      case "$res" in
        *UPDATE_INCOMPATIBLE*) fail "the installed $PKG is signed with another key: uninstall it first (adb uninstall $PKG), which deletes its data" ;;
        *) fail "could not install $APK: ${res##*$'\n'}" ;;
      esac
    }
  fi
  sh_ pm path "$PKG" >/dev/null 2>&1 || fail "$PKG is not installed on the device"

  local run_id
  run_id=$(date -u +%Y-%m-%dT%H-%M-%S-000Z)
  if [ -n "${ONLY:-}" ]; then OUT=".visualice/native-probe"; rm -rf "$OUT"
  else OUT=".visualice/sites/$SITE/runs/$run_id"; fi
  mkdir -p "$OUT"
  : >"$OUT/shots.tsv"

  trap restore_device EXIT
  setup_device
  local spec name w h dpi
  for spec in "${DEVICES[@]}"; do
    read -r name w h dpi <<<"$spec"
    [ -z "${ONLY_DEVICE:-}" ] || [ "$ONLY_DEVICE" = "$name" ] || continue
    DEVICE=$name W=$w H=$h
    sh_ wm size "${w}x${h}"
    sh_ wm density "$dpi"
    sleep 2
    tidy_status_bar
    screens
  done

  if [ -n "${ONLY:-}" ]; then
    echo "probe shots in $OUT/screenshots (not a run)" >&2
    exit 0
  fi
  make_thumbs
  write_run "$run_id"
  ln -sfn "$run_id" ".visualice/sites/$SITE/runs/latest"
  echo "run: $OUT" >&2
  echo "view: npx -y visualice@0.3.0 serve --site=$SITE --open" >&2
}

# Smaller copies for the viewer's zoomed-out canvas and the site card: a thumbnail
# (480 px wide) and an in-between step (1024 px). With sips (macOS) or ImageMagick;
# without either, the viewer uses the full shots, which is slower to zoom through.
resize() { # resize <in> <width> <out>
  if command -v sips >/dev/null; then
    sips -s format jpeg -s formatOptions 70 --resampleWidth "$2" "$1" --out "$3" >/dev/null 2>&1
  elif command -v magick >/dev/null; then magick "$1" -resize "$2x" -quality 70 "$3"
  elif command -v convert >/dev/null; then convert "$1" -resize "$2x" -quality 70 "$3"
  else return 1; fi
}
make_thumbs() {
  local file
  cut -f7 "$OUT/shots.tsv" | while read -r file; do
    [ -n "$file" ] || continue
    resize "$OUT/$file" 480 "$OUT/${file%.png}.thumb.jpg" || { echo "  (no sips or ImageMagick: no thumbnails)" >&2; return 0; }
    resize "$OUT/$file" 1024 "$OUT/${file%.png}.mid.jpg" || true
  done
}

# crawl-map.json and viewer-data.json, from shots.tsv, in the shape visualice serve reads.
write_run() {
  RUN_ID=$1 OUT=$OUT PLATFORM=android APP_ID=$PKG SITE=$SITE TITLE=$TITLE DEVICES_SPEC="$(printf '%s\n' "${DEVICES[@]}")" \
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

main "$@"
