#!/usr/bin/env bash
# visualice-native: every screen of an iOS app, shot on each simulator into a visualice
# run. Written by an agent following the visualice-native skill; rerun it with
# `bash visualice.ios.sh` to reshoot without the agent.
#
#   bash visualice.ios.sh                  shoot everything into a new run
#   ONLY=/settings bash visualice.ios.sh   shoot one screen into .visualice/native-probe/
#   ONLY_DEVICE=phone bash visualice.ios.sh  one device only (with ONLY, or alone)
#
# Then view it: npx -y visualice@0.3.0 serve --site=<SITE below> --open
#
# Needs Xcode with an iOS Simulator runtime, node (for writing the run's JSON), and AXe
# (brew install cameroncooke/axe/axe) only if a screen taps, types or swipes. It shoots
# on simulators of its own ("visualice phone (iPhone 17 Pro)", …), created on first use
# and left in place for the next run; it shuts down the ones it booted.
set -euo pipefail

# ---- The app -----------------------------------------------------------------
BUNDLE="com.visualice.thirdpour"  # bundle identifier of the build being shot
APP="build/ThirdPour.app"      # the Simulator build (.app), installed before each run
SITE="$BUNDLE-ios"             # folder under .visualice/sites/, and the viewer's site name
TITLE="Third Pour (iOS)"       # shown in the viewer
KEEP_DATA=0                    # 1 = don't reinstall the app before each screen (signed in)
APPEARANCE=light               # light or dark

# Devices: "<name> <simulator device type>" (xcrun simctl list devicetypes). An iPhone
# and an iPad by default; the viewer shows a column per device.
DEVICES=(
  "phone iPhone 17 Pro"
  "tablet iPad Pro 13-inch (M5)"
)

# Runs before every screen, after the reinstall and before the app opens: grant
# permissions so their alerts don't cover the screen, and so on.
before_each() {
  : # grant photos; grant location
}

# ---- The screens ---------------------------------------------------------------
# One function per state: how to get there from a cold start. Helpers:
#   open_link <url>        open a URL (custom scheme or universal link) in the app
#   open_app [args...]     launch the app; `-key value` arguments land in UserDefaults
#   tap <label|id|value> <text>  tap the element whose accessibility label / identifier /
#                          value matches (case-insensitive, whole label or one line or
#                          comma-separated part of it), on a sheet or a system alert;
#                          waits for it to appear and for the screen to settle
#   tap field <n>          tap the nth text field on screen
#   type_text <text>       type into the focused field
#   key <return|escape|tab|backspace>   press a key
#   wait_for <label|id|value|field> <text>   wait until the element is on screen
#   wait_gone <label|id|value|field> <text>  wait until it has gone (a closed sheet)
#   tap_at <x%> <y%>       tap a point in percent of the screen (decimals work), for what has no label
#   swipe <up|down|left|right>   scroll that way (down shows what is below)
#   grant <service>        allow a permission (photos, location, contacts, microphone, …:
#                          xcrun simctl privacy lists them)
#   pause <seconds>
# $DEVICE is the device being shot (its name in DEVICES), for a screen reached a
# different way on a tablet:
#   if [ "$DEVICE" = tablet ]; then tap label "Sidebar"; fi
# tap, type_text, key, wait_for and swipe need AXe.
# Sign in types into the form (a placeholder is a field's value, not its label); the app
# then stays signed in across the relaunch every open_link does (the flag is in
# UserDefaults).
sign_in()         { open_app; tap value "Email"; type_text "mara@example.com"
                    tap value "Password"; type_text "espresso"; tap label "Sign in"; wait_for label "Brews"; }
sign_in_page()    { open_app; wait_for value "Email"; }
sign_in_missing() { sign_in_page; tap label "Sign in"; wait_for label "Enter your email"; }
brews()           { sign_in; }
brews_sort()      { brews; tap label "Sort"; wait_for label "Rating"; }
brews_new()       { brews; tap label "New brew"; wait_for label "Method"; }
brew()            { sign_in; open_link "thirdpour://brews/1"; wait_for label "Tasting notes"; }
brew_more()       { brew; tap label "More"; wait_for label "Duplicate"; }
brew_delete()     { brew_more; tap label "Delete"; wait_for label "Delete this brew?"; }
saved()           { sign_in; tap label "Saved"; wait_for label "Nothing saved yet"; }
profile()         { sign_in; tap label "Profile"; wait_for label "Display name"; }
profile_empty()   { profile; tap label "Save"; wait_for label "Name can't be empty"; }
settings()        { sign_in; open_link "thirdpour://settings"; wait_for label "Notifications"; }
sign_out()        { settings; tap label "Sign out"; wait_for label "Sign out?"; }
# About has no link: tap through from Settings.
about()           { settings; tap label "About"; wait_for label "Third Pour 1.0"; }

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
  state delete modal "Delete this brew? alert" brew_delete
  route /saved "Saved"
  state default default "Nothing saved yet" saved
  route /profile "Profile"
  state default default "Profile" profile
  state empty-name validation "Empty name error" profile_empty
  route /settings "Settings"
  state default default "Settings" settings
  state sign-out-alert modal "Sign out? alert" sign_out
  route /settings/about "About"
  state default default "About" about
}

# ---- The machinery (no need to edit below) ----------------------------------------
fail() { echo "$*" >&2; exit 1; }
sim() { xcrun simctl "$@" </dev/null; }
axe_() {
  command -v axe >/dev/null || fail "tapping needs AXe: brew install cameroncooke/axe/axe"
  axe "$@" --udid "$UDID" </dev/null
}

# Wait until the app is running in the foreground (a launch that crashes, or a URL the
# app doesn't take, fails here).
in_front() { # in_front <what, for errors>
  local n
  for n in $(seq 1 30); do
    sim spawn "$UDID" launchctl list 2>/dev/null | grep -q "UIKitApplication:$BUNDLE\[" && return 0
    sleep 0.5
  done
  fail "$1, but the app is not running (did it crash? see Console.app or simctl spawn log)"
}
open_app() {
  sim launch --terminate-running-process "$UDID" "$BUNDLE" "$@" >/dev/null || fail "could not launch $BUNDLE"
  in_front "launched $BUNDLE"
}
# A URL that arrives before the app is in front stops at an "Open in …?" prompt, so the
# app is launched and settled first; if the prompt shows anyway, AXe answers it.
open_link() {
  local ui
  open_app; settle || true
  sim openurl "$UDID" "$1" || fail "could not open $1"
  if command -v axe >/dev/null; then
    sleep 0.5
    # describe-ui can't read the screen at all while the iPhone's prompt is up.
    ui=$(axe describe-ui --minimal-keys --udid "$UDID" 2>/dev/null </dev/null) || ui="Open in “"
    case "$ui" in *"Open in “"*) axe tap --label Open --udid "$UDID" >/dev/null 2>&1 </dev/null || true ;; esac
  fi
  in_front "opened $1"
}
grant() { sim privacy "$UDID" grant "$1" "$BUNDLE"; }
pause() { sleep "$1"; }
type_text() { axe_ type "$1" >/dev/null; }
key() {
  case "$1" in return) set -- 40 ;; escape) set -- 41 ;; backspace) set -- 42 ;; tab) set -- 43 ;;
    *) fail "key: $1 is not return, escape, tab or backspace" ;; esac
  axe_ key "$1" >/dev/null
}

# Finding what to tap. A label matches ignoring case and the kind of apostrophe or quote,
# as a whole, as one of its lines, or as one comma-separated part (VoiceOver joins a
# cell's texts with ", "); an id matches only as a whole. `field <n>` is the nth text
# field on screen. The first enabled match wins, else the first match.
FIND_MATCH='
  const { ATTR: attr, WANT: raw } = process.env;
  const norm = (s) => String(s).toLowerCase().replace(/[‘’]/g, "\x27").replace(/[“”]/g, "\x22");
  const want = norm(raw);
  const matches = (v) => {
    if (v == null || v === "") return false;
    v = norm(v);
    if (v === want) return true;
    if (attr === "id") return false;
    return v.split("\n").includes(want) || v.split(", ").includes(want);
  };'
# Prints the frame "x y w h" (points) from AXe's tree of the screen; if the tree has no
# match, "ref <snapshot> <ref>" from AXe's agent snapshot, which also reads sheets and
# other windows the tree leaves out.
find_el() {
  local attr=$1 want=$2 hit
  case "$attr" in label | id | value | field) ;; *) fail "tap: $attr is not label, id, value or field" ;; esac
  hit=$(axe_ describe-ui --minimal-keys 2>/dev/null | ATTR=$attr WANT=$want node -e "$FIND_MATCH"'
    const key = { label: "AXLabel", id: "AXUniqueId", value: "AXValue" }[attr];
    let tree; try { tree = JSON.parse(require("fs").readFileSync(0, "utf8")); } catch { process.exit(0); }
    const all = [], walk = (n) => { if (!n) return; all.push(n); (n.children || []).forEach(walk); };
    (Array.isArray(tree) ? tree : [tree]).forEach(walk);
    const isField = (n) => /^(TextField|SecureTextField|TextView|SearchField)$/.test(n.type || "");
    const hits = attr === "field" ? all.filter(isField).slice(Number(raw) - 1, Number(raw))
      : all.filter((n) => n.type !== "Application" && matches(n[key]));
    // A control before a text with the same label (a "Sign in" title above its button).
    const isText = (n) => /^(StaticText|GenericElement|Heading|Image|Group|Other)$/.test(n.type || "");
    const on = hits.filter((n) => n.enabled !== false);
    const el = on.find((n) => !isText(n)) || on[0] || hits[0];
    if (el && el.frame) console.log([el.frame.x, el.frame.y, el.frame.width, el.frame.height].map(Math.round).join(" "));')
  [ -n "$hit" ] || hit=$(agent_snapshot | ATTR=$attr WANT=$want node -e "$FIND_MATCH"'
    let snap = "", rows = [];
    for (const line of require("fs").readFileSync(0, "utf8").split("\n")) {
      let c; try { c = JSON.parse(line).data.capture; } catch { continue; }
      snap = snap || c.snapshotID;
      rows.push(...(c.targets || []), ...(c.text || []));
    }
    // A row is ref|action|role|label|value|id; a label may itself hold a "|".
    const els = rows.map((r) => { const f = r.split("|");
      return { ref: f[0], action: f[1], role: f[2], label: f.slice(3, -2).join("|"), value: f[f.length - 2], id: f[f.length - 1] }; });
    const isField = (e) => /text-field|text-view|search-field/.test(e.role);
    const hits = attr === "field" ? els.filter(isField).slice(Number(raw) - 1, Number(raw))
      : els.filter((e) => matches(e[attr]));
    const el = hits.find((e) => e.action !== "text") || hits[0];
    if (el && snap) console.log("ref", snap, el.ref);')
  echo "$hit"
}
# Every row of AXe's agent snapshot, one JSON page per line (64 rows a page).
agent_snapshot() {
  local first snap total off
  first=$(axe_ describe-ui --agent --view full --row-limit 64 2>/dev/null) || return 0
  printf '%s\n' "$first"
  read -r snap total < <(printf '%s' "$first" | node -e '
    try { const c = JSON.parse(require("fs").readFileSync(0, "utf8")).data.capture;
      console.log(c.snapshotID, c.totalRows || 0); } catch { console.log("- 0"); }')
  for ((off = 64; off < total; off += 64)); do
    axe_ describe-ui --agent --view full --snapshot-id "$snap" --row-offset "$off" --row-limit 64 2>/dev/null || break
    echo
  done
}
look_for() {
  local b="" n
  for n in 1 2 3 4 5 6 7 8; do
    b=$(find_el "$1" "$2"); [ -n "$b" ] && { echo "$b"; return 0; }
    sleep 0.5
  done
  return 1
}
wait_for() { look_for "$1" "$2" || fail "nothing with $1 \"$2\" on screen"; }
# Wait until nothing matches: a sheet, alert or toast has gone.
wait_gone() {
  local n
  for n in $(seq 1 20); do
    [ -z "$(find_el "$1" "$2")" ] && return 0
    sleep 0.5
  done
  fail "$1 \"$2\" is still on screen"
}
# A system alert (notifications, "Open in …?") is in neither of AXe's reads, but its own
# --label lookup reaches it, with the text exactly as shown: curly apostrophe and all.
tap_system() {
  local v
  for v in "$1" "${1//\'/’}"; do
    axe_ tap --label "$v" >/dev/null 2>&1 && return 0
  done
  return 1
}
tap() {
  local b
  if ! b=$(look_for "$1" "$2"); then
    [ "$1" = label ] && tap_system "$2" && return 0
    fail "nothing with $1 \"$2\" on screen"
  fi
  # An alert or sheet ignores touches, and is still moving, until it has finished coming
  # in: let the screen settle, then find it again where it came to rest.
  settle 4 || true
  local again; again=$(find_el "$1" "$2"); [ -z "$again" ] || b=$again
  set -- $b
  if [ "$1" = ref ]; then axe_ tap --agent --snapshot-id "$2" --ref "$3" >/dev/null
  else axe_ tap -x $(( $1 + $3 / 2 )) -y $(( $2 + $4 / 2 )) >/dev/null; fi
}

# A point in percent of the current device's screen (in points), so one line works on
# every size.
# n percent of a size, as whole pixels or points (n may have decimals: 7.5).
pct() { awk -v s="$1" -v n="$2" 'BEGIN { printf "%d", s * n / 100 }'; }
tap_at() { axe_ tap -x "$(pct "$W" "$1")" -y "$(pct "$H" "$2")" >/dev/null; }
swipe() { # swipe <up|down|left|right>: scroll that way (down shows what is below)
  local cx=$(( W / 2 )) cy=$(( H / 2 )) dx=$(( W / 3 )) dy=$(( H / 3 )) a
  case "$1" in
    down) a="$cx $(( cy + dy )) $cx $(( cy - dy ))" ;;
    up) a="$cx $(( cy - dy )) $cx $(( cy + dy ))" ;;
    right) a="$(( cx + dx )) $cy $(( cx - dx )) $cy" ;;
    left) a="$(( cx - dx )) $cy $(( cx + dx )) $cy" ;;
    *) fail "swipe: $1 is not up, down, left or right" ;;
  esac
  set -- $a
  axe_ swipe --start-x "$1" --start-y "$2" --end-x "$3" --end-y "$4" --duration 0.3 >/dev/null
}

shot() { sim io "$UDID" screenshot --type=png "$1" >/dev/null 2>&1; }
# Wait until two screen grabs in a row are identical: animations and loading done.
# Fails if the screen still changes after <tries> grabs (10 by default, about 4s).
settle() { # settle [tries]
  local tmp a b n
  tmp=$(mktemp -d)
  shot "$tmp/s.png"; a=$(cksum <"$tmp/s.png")
  for n in $(seq 1 "${1:-10}"); do
    sleep 0.3
    shot "$tmp/s.png"; b=$(cksum <"$tmp/s.png")
    [ "$a" = "$b" ] && { rm -rf "$tmp"; return 0; }
    a=$b
  done
  rm -rf "$tmp"
  return 1
}

fresh() {
  sim terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  if [ "$KEEP_DATA" != 1 ]; then
    sim uninstall "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
    sim keychain "$UDID" reset >/dev/null 2>&1 || true
    sim install "$UDID" "$APP" || fail "could not install $APP"
  fi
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
    settle || echo "  ! screen still changing after 4s; shooting anyway" >&2
    shot "$OUT/$file"
    printf 'ok\n' >&2
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t\n' "$ROUTE_URL" "$ROUTE_TITLE" "$id" "$kind" "$label" "$DEVICE" "$file" >>"$OUT/shots.tsv"
  else
    out=${out//$'\t'/ }; out=${out##*$'\n'}
    [ -n "$out" ] || out="a step of $fn failed without a message"
    printf 'FAILED: %s\n' "$out" >&2
    printf '%s\t%s\t%s\t%s\t%s\t%s\t\t%s\n' "$ROUTE_URL" "$ROUTE_TITLE" "$id" "$kind" "$label" "$DEVICE" "$out" >>"$OUT/shots.tsv"
  fi
}

# The simulator for a device ("visualice phone (iPhone 17 Pro)"), created on the newest
# iOS runtime the first time; and the device type's screen as "<width px> <height px>
# <scale>".
sim_udid() { # sim_udid <name> <device type>
  local want="visualice $1 ($2)" udid runtime
  udid=$(sim list devices available -j | WANT=$want node -e '
    const d = JSON.parse(require("fs").readFileSync(0, "utf8")).devices;
    const hit = Object.entries(d).filter(([rt]) => rt.includes(".iOS-")).reverse()
      .flatMap(([, list]) => list).find((x) => x.name === process.env.WANT);
    if (hit) console.log(hit.udid);')
  if [ -z "$udid" ]; then
    runtime=$(sim list runtimes available -j | node -e '
      const r = JSON.parse(require("fs").readFileSync(0, "utf8")).runtimes.filter((x) => x.platform === "iOS");
      if (r.length) console.log(r[r.length - 1].identifier);')
    [ -n "$runtime" ] || fail "no iOS Simulator runtime: install one (xcodebuild -downloadPlatform iOS)"
    udid=$(sim create "$want" "$2" "$runtime") || fail "could not create a \"$2\" simulator (xcrun simctl list devicetypes)"
  fi
  echo "$udid"
}
screen_of() { # screen_of <device type>
  local dir
  dir=$(sim list devicetypes -j | WANT=$1 node -e '
    const t = JSON.parse(require("fs").readFileSync(0, "utf8")).devicetypes.find((x) => x.name === process.env.WANT);
    if (t) console.log(t.bundlePath);')
  [ -n "$dir" ] || fail "no simulator device type \"$1\" (xcrun simctl list devicetypes)"
  local p="$dir/Contents/Resources/profile.plist"
  echo "$(plutil -extract mainScreenWidth raw "$p") $(plutil -extract mainScreenHeight raw "$p") $(plutil -extract mainScreenScale raw "$p")"
}

BOOTED=() # simulators this run booted, shut down at the end
restore_device() {
  local u
  for u in "${BOOTED[@]+"${BOOTED[@]}"}"; do
    sim status_bar "$u" clear >/dev/null 2>&1 || true
    sim shutdown "$u" >/dev/null 2>&1 || true
  done
}
# bootstatus can wait forever on a stalled boot (SpringBoard crashing as it starts, when
# the simulator service has lost its screens), so each try gets 10 minutes, enough for
# a new simulator's first boot, then the simulator is shut down and booted once more.
boot_sim() { # boot_sim <udid> <name>
  local try
  for try in 1 2; do
    perl -e 'alarm shift; exec @ARGV' 600 "$(xcrun -f simctl)" bootstatus "$1" -b </dev/null >/dev/null 2>&1 && return
    sim shutdown "$1" >/dev/null 2>&1 || true
  done
  fail "the $2 simulator would not boot: restart the simulator service (xcrun simctl shutdown all; killall -9 com.apple.CoreSimulator.CoreSimulatorService) and run again"
}
use_device() { # use_device <name> <device type>
  UDID=$(sim_udid "$1" "$2")
  if ! sim list devices | grep -q "$UDID) (Booted)"; then
    BOOTED+=("$UDID")
    boot_sim "$UDID" "$1"
  fi
  # iPadOS 26 opens apps in resizable windows, with a resize handle in the corner of
  # every shot: switch this simulator (the script's own) to Full Screen Apps, once.
  if [[ "$2" == iPad* ]] && [ "$(sim spawn "$UDID" defaults read com.apple.springboard SBMedusaMultitaskingEnabled 2>/dev/null)" != 0 ]; then
    sim spawn "$UDID" defaults write com.apple.springboard SBMedusaMultitaskingEnabled -bool false
    sim spawn "$UDID" defaults write com.apple.springboard SBChamoisWindowingEnabled -bool false
    sim shutdown "$UDID" >/dev/null
    boot_sim "$UDID" "$1"
  fi
  # The swipe-typing tip covers the screen the first time a keyboard shows on a new simulator.
  sim spawn "$UDID" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
  sim ui "$UDID" appearance "$APPEARANCE" >/dev/null
  # A tidy status bar: 9:41, full battery and signal.
  sim status_bar "$UDID" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100 >/dev/null
  [ "$KEEP_DATA" = 1 ] || [ -z "$APP" ] || sim install "$UDID" "$APP" || fail "could not install $APP"
  sim get_app_container "$UDID" "$BUNDLE" >/dev/null 2>&1 || fail "$BUNDLE is not installed on the $1 simulator"
}

main() {
  command -v xcrun >/dev/null && xcrun simctl help >/dev/null 2>&1 || fail "xcrun simctl is missing: install Xcode and run xcode-select -s /Applications/Xcode.app"
  command -v node >/dev/null || fail "node is not on the PATH"
  [ "$KEEP_DATA" = 1 ] || [ -d "$APP" ] || fail "APP must be the Simulator build (.app) to install: build it first"
  [ -z "$APP" ] || [ "$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist" 2>/dev/null)" = "$BUNDLE" ] ||
    fail "$APP is not $BUNDLE (its Info.plist says $(plutil -extract CFBundleIdentifier raw "$APP/Info.plist" 2>/dev/null))"

  local run_id spec name type specs=() w h scale
  for spec in "${DEVICES[@]}"; do
    read -r name type <<<"$spec"
    read -r w h scale <<<"$(screen_of "$type")"
    specs+=("$name $w $h $(node -e "console.log(Math.round($scale * 160))")")
  done

  run_id=$(date -u +%Y-%m-%dT%H-%M-%S-000Z)
  if [ -n "${ONLY:-}" ]; then OUT=".visualice/native-probe"; rm -rf "$OUT"
  else OUT=".visualice/sites/$SITE/runs/$run_id"; fi
  mkdir -p "$OUT"
  : >"$OUT/shots.tsv"

  trap restore_device EXIT
  for spec in "${DEVICES[@]}"; do
    read -r name type <<<"$spec"
    [ -z "${ONLY_DEVICE:-}" ] || [ "$ONLY_DEVICE" = "$name" ] || continue
    read -r w h scale <<<"$(screen_of "$type")"
    DEVICE=$name W=$(node -e "console.log(Math.round($w / $scale))") H=$(node -e "console.log(Math.round($h / $scale))")
    printf '%s: %s\n' "$name" "$type" >&2
    use_device "$name" "$type"
    screens
  done

  if [ -n "${ONLY:-}" ]; then
    echo "probe shots in $OUT/screenshots (not a run)" >&2
    exit 0
  fi
  make_thumbs
  DEVICES_SPEC=$(printf '%s\n' "${specs[@]}") write_run "$run_id"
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
  RUN_ID=$1 OUT=$OUT PLATFORM=ios APP_ID=$BUNDLE SITE=$SITE TITLE=$TITLE DEVICES_SPEC="$DEVICES_SPEC" \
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
