#!/bin/bash
# NERV // Unit-01 for Omarchy: full install.
#
# Installs the theme as your own copy (so its kitty, Neovim and Hyprland files
# apply), the SEELE lock screen, the NERV screensaver, the bar widgets, the
# terminal greeting and the prompt. Read this script before running it.
#
# Everything it replaces is copied to ~/.local/share/nerv-unit-01/backup-<time>/
# first, and ~/.local/share/nerv-unit-01/uninstall.sh puts it back.
#
# usage: extras/install.sh [--dry-run] [--yes] [--hide-stock-battery]
#   --dry-run             print what would change, change nothing
#   --yes                 don't ask before starting
#   --hide-stock-battery  take Omarchy's battery icon off the bar (the NERV
#                         battery tag shows the same thing)
set -uo pipefail

SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SHARE=$HOME/.local/share/nerv-unit-01
THEMES=$HOME/.config/omarchy/themes
THEME=$THEMES/nerv-unit-01
PLUG=$HOME/.config/omarchy/plugins
HOOKS=$HOME/.config/omarchy/hooks
STAMP=$(date +%Y%m%d-%H%M%S)
BK=$SHARE/backup-$STAMP

dry=false yes=false hide_battery=false
for a in "$@"; do
  case $a in
    --dry-run) dry=true ;;
    --yes | -y) yes=true ;;
    --hide-stock-battery) hide_battery=true ;;
    -h | --help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $a (try --help)" >&2; exit 2 ;;
  esac
done

say()  { printf '\e[1;38;2;158;240;26m▶\e[0m %s\n' "$*"; }
note() { printf '  %s\n' "$*"; }
warn() { printf '\e[1;38;2;251;140;42m!\e[0m %s\n' "$*" >&2; }
die()  { printf '\e[1;38;2;240;56;79m✗\e[0m %s\n' "$*" >&2; exit 1; }
run()  { if $dry; then printf '  [dry-run] %s\n' "$*" >&2; else "$@"; fi; }

# ---- run from a stable copy ------------------------------------------------------
# After `omarchy theme install`, this script lives inside the theme folder that it
# is about to replace, so it continues from a copy in ~/.local/share/nerv-unit-01.
if ! $dry && [[ $SRC == "$THEMES"/* && -z ${NERV_RELOCATED:-} ]]; then
  mkdir -p "$SHARE"
  rm -rf "$SHARE/src.new" && cp -a "$SRC" "$SHARE/src.new" && rm -rf "$SHARE/src" && mv "$SHARE/src.new" "$SHARE/src"
  NERV_RELOCATED=1 exec bash "$SHARE/src/extras/install.sh" "$@"
fi

# ---- checks --------------------------------------------------------------------
command -v omarchy >/dev/null || die "This is an Omarchy theme: omarchy was not found."
ver=$(omarchy version 2>/dev/null | cut -d- -f1)
if [[ -z $ver || $(printf '%s\n%s\n' 4.6.0 "$ver" | sort -V | head -1) != 4.6.0 ]]; then
  die "Needs Omarchy 4.6 or newer (found '${ver:-unknown}'). Run: omarchy update"
fi
for cmd in jq hyprctl omarchy-shell quickshell /usr/bin/python3; do
  command -v "$cmd" >/dev/null || die "missing $cmd"
done
[[ $(omarchy-shell lock isLocked 2>/dev/null) == "false" ]] || die "The Omarchy shell isn't answering (or the screen is locked); run this from your desktop session."
missing=()
for cmd in kitty fastfetch starship ttfx; do command -v "$cmd" >/dev/null || missing+=("$cmd"); done

say "NERV // Unit-01 for Omarchy $ver"
note "source:  $SRC"
note "backup:  $BK"
if (( ${#missing[@]} )); then
  warn "not installed: ${missing[*]} (the terminal backdrop, greeting, prompt and screensaver use them)"
  note "install them with: omarchy pkg add ${missing[*]}"
fi
term=$(xdg-terminal-exec --print-id 2>/dev/null || true)
[[ $term == *kitty* ]] || warn "your default terminal is '${term:-unknown}', not kitty: the NERV backdrop, Eva face and screensaver need kitty (omarchy install terminal kitty)"
cat <<EOF

This will:
  - install the theme as ~/.config/omarchy/themes/nerv-unit-01 and apply it
  - replace Omarchy's lock, idle, workspaces and clock with patched copies
    (eva.lock, eva.idle, eva.workspaces, eva.clock), kept current by eva-shell-sync
    after every omarchy update
  - add bar widgets eva.activity-limit (battery tag) and eva.icon-colors
  - install the terminal greeting (~/.bashrc block), ~/.config/starship.toml,
    ~/.config/fastfetch/nerv.jsonc, ~/.config/hypr/nerv.lua, a tmux status line,
    Neovim's nvimgelion colours, and three Omarchy hooks
  - restart the Omarchy shell (the bar blinks once)
EOF
$hide_battery && note "  - take omarchy.power (the stock battery icon) off the bar"
if ! $yes && ! $dry; then
  read -r -p $'\nContinue? [y/N] ' ok
  [[ $ok == [yY]* ]] || { echo "Nothing changed."; exit 0; }
fi

# ---- backup bookkeeping ----------------------------------------------------------
# installed.txt lines: "new <path>" (did not exist; uninstall deletes it) or
# "replaced <path>" (uninstall copies the backup back).
run mkdir -p "$BK"
$dry || { omarchy theme current >"$BK/theme.name" 2>/dev/null || true; readlink -f "$HOME/.local/state/omarchy/current/background" >"$BK/background.path" 2>/dev/null || true; }
backup() {  # <path> : keep a copy and record whether it existed
  local p=$1 rel=${1#"$HOME"/}
  if $dry; then return 0; fi
  grep -qxF "new $p" "$BK/installed.txt" 2>/dev/null && return 0
  grep -qxF "replaced $p" "$BK/installed.txt" 2>/dev/null && return 0
  if [[ -e $p || -L $p ]]; then
    mkdir -p "$BK/files/$(dirname "$rel")"
    cp -a "$p" "$BK/files/$rel"
    echo "replaced $p" >>"$BK/installed.txt"
  else
    echo "new $p" >>"$BK/installed.txt"
  fi
}
place() {  # <src> <dest> [mode] : back up dest, then install src there
  local src=$1 dest=$2 mode=${3:-}
  backup "$dest"
  run mkdir -p "$(dirname "$dest")"
  if [[ -d $src ]]; then
    run rm -rf "$dest"
    run cp -a "$src" "$dest"
  elif [[ -n $mode ]]; then
    run install -m "$mode" "$src" "$dest"
  else
    run install -m 644 "$src" "$dest"
  fi
}
backup "$HOME/.config/omarchy/shell.json"   # plugin choices and bar layout live here

# ---- theme -----------------------------------------------------------------------
say "Theme"
backup "$THEME"
run rm -rf "$THEME"
run mkdir -p "$THEME"
if ! $dry; then
  (cd "$SRC" && tar --exclude=./.git --exclude=./extras --exclude=./screenshots \
      --exclude=./README.md --exclude=./LICENSE -cf - .) | (cd "$THEME" && tar -xf -)
fi

# ---- scripts, tools, plugins, hooks ---------------------------------------------
say "Scripts and tools"
for f in "$SRC"/extras/bin/*; do place "$f" "$HOME/.local/bin/$(basename "$f")" 755; done
place "$SRC/extras/tools" "$SHARE/tools"
place "$SRC/extras/seele-splash" "$SHARE/seele-splash"
place "$SRC/extras/uninstall.sh" "$SHARE/uninstall.sh" 755
for p in eva.activity-limit eva.icon-colors; do place "$SRC/extras/plugins/$p" "$PLUG/$p"; done
for d in post-update.d theme-set.d font-set.d; do
  for f in "$SRC/extras/hooks/$d"/*; do place "$f" "$HOOKS/$d/$(basename "$f")" 755; done
done

# ---- terminal, prompt, editors --------------------------------------------------
say "Terminal greeting, prompt, Hyprland, tmux, Neovim"
place "$SRC/extras/config/fastfetch/nerv.jsonc" "$HOME/.config/fastfetch/nerv.jsonc"
place "$SRC/extras/config/fastfetch/nerv" "$HOME/.config/fastfetch/nerv"
place "$SRC/extras/config/fastfetch/oni-mask.txt" "$HOME/.config/fastfetch/oni-mask.txt"
place "$SRC/extras/config/starship.toml" "$HOME/.config/starship.toml"
place "$SRC/extras/config/hypr/nerv.lua" "$HOME/.config/hypr/nerv.lua"

# Line edits: each is marked, so uninstall removes just that line or block.
bashrc=$HOME/.bashrc
if [[ -f $bashrc ]] && ! grep -q 'nerv-unit-01 greeting\|fastfetch/nerv.jsonc' "$bashrc"; then
  backup "$bashrc"
  if $dry; then note "[dry-run] append greeting block to ~/.bashrc"; else { echo; cat "$SRC/extras/config/bashrc-greeting.sh"; } >>"$bashrc"; fi
fi
hyprl=$HOME/.config/hypr/hyprland.lua
if [[ -f $hyprl ]] && ! grep -q 'require("hypr.nerv")' "$hyprl"; then
  backup "$hyprl"
  line='require("hypr.nerv")  -- nerv-unit-01: NERV screensaver window rules'
  if $dry; then note "[dry-run] add $line to hyprland.lua"
  elif grep -q '^require("hypr.autostart")' "$hyprl"; then
    sed -i "/^require(\"hypr.autostart\")/a $line" "$hyprl"
  else
    printf '\n%s\n' "$line" >>"$hyprl"
  fi
fi
tmuxc=$HOME/.config/tmux/tmux.conf
if [[ -f $tmuxc ]] && ! grep -q 'current/theme/tmux.conf' "$tmuxc"; then
  backup "$tmuxc"
  if $dry; then note "[dry-run] source the theme's tmux.conf from tmux.conf"
  else printf '\n# nerv-unit-01: theme status line (absent in other themes, so -q)\nsource-file -q ~/.local/state/omarchy/current/theme/tmux.conf\n' >>"$tmuxc"; fi
fi
kittyc=$HOME/.config/kitty/kitty.conf
if [[ -f $kittyc ]]; then
  backup "$kittyc"
  if ! grep -q 'kitty-overrides.conf' "$kittyc"; then
    if $dry; then note "[dry-run] include the theme's kitty-overrides.conf"
    else printf '\n# nerv-unit-01: EVA tab titles (absent in other themes)\ninclude ~/.local/state/omarchy/current/theme/kitty-overrides.conf\n' >>"$kittyc"; fi
  fi
  # Name all four font faces (kitty can otherwise pick an italic face as regular).
  font=$(omarchy font current 2>/dev/null || true)
  [[ -n $font ]] && run "$HOOKS/font-set.d/10-kitty-faces" "$font"
fi
if [[ -d $HOME/.config/nvim/lua/plugins ]]; then
  place "$SRC/extras/config/nvim/nvimgelion.lua" "$HOME/.config/nvim/lua/plugins/nvimgelion.lua"
fi
if ! $dry; then
  hyprctl reload >/dev/null 2>&1 || true
  errs=$(hyprctl configerrors 2>/dev/null | grep -v '^$' || true)
  [[ -z $errs ]] || warn "Hyprland reports config errors: $errs"
fi

# ---- apply the theme -------------------------------------------------------------
say "Applying the theme"
run omarchy theme set nerv-unit-01 >/dev/null
# Reinstalling over this theme keeps the wallpaper that was showing.
if ! $dry && [[ $(cat "$BK/theme.name" 2>/dev/null) =~ ^[Nn]erv[-\ ][Uu]nit[-\ ]01$ ]]; then
  prev_bg=$(basename "$(cat "$BK/background.path" 2>/dev/null)")
  [[ -n $prev_bg && -f $THEME/backgrounds/$prev_bg ]] && omarchy theme bg set "$THEME/backgrounds/$prev_bg" >/dev/null 2>&1
fi

# ---- shell plugins ---------------------------------------------------------------
say "SEELE lock, screensaver, workspaces and clock"
for x in lock idle workspaces clock; do
  if [[ -d $PLUG/eva.$x ]]; then
    note "eva.$x already present: kept, and rebuilt below"
    backup "$PLUG/eva.$x"
  else
    backup "$PLUG/eva.$x"
    # The clone tool names a copy <user>.<name>; these are always eva.<name>.
    run env USER=eva omarchy plugin clone "omarchy.$x" >/dev/null || warn "could not clone omarchy.$x"
  fi
done
if ! $dry; then
  "$HOME/.local/bin/eva-shell-sync" --force
  rc=$?
  case $rc in
    0) ;;
    3) warn "some bar widgets kept Omarchy's stock look (see above)" ;;
    *) warn "eva-shell-sync failed (exit $rc): the lock is Omarchy's stock one; run eva-shell-sync for details" ;;
  esac
  for i in $(seq 1 40); do [[ $(omarchy-shell lock isLocked 2>/dev/null) == "false" ]] && break; sleep 0.25; done
fi

say "Bar widgets"
run omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
run omarchy bar put eva.activity-limit --after omarchy.audio >/dev/null 2>&1 \
  || run omarchy bar put eva.activity-limit --section right >/dev/null || warn "could not add eva.activity-limit"
run omarchy bar put eva.icon-colors --after eva.activity-limit >/dev/null || warn "could not add eva.icon-colors"
if $hide_battery && ! $dry; then
  sj=$HOME/.config/omarchy/shell.json
  if jq -e '[.bar.layout[]? | arrays | .[] | select(.id == "omarchy.power")] | length > 0' "$sj" >/dev/null; then
    jq '.bar.layout |= map_values(if type == "array" then map(select(.id != "omarchy.power")) else . end)' "$sj" >"$sj.nerv" && mv "$sj.nerv" "$sj"
    touch "$BK/hid-battery"
  fi
fi

# ---- done ------------------------------------------------------------------------
$dry && { say "Dry run finished: nothing was changed."; exit 0; }
say "NERV // Unit-01 is active."
cat <<EOF

  Open a new kitty terminal        Eva face greeting, NERV prompt and backdrop
  omarchy-shell lock preview       SEELE lock screen (click to close)
  nerv-launch-screensaver force    NERV screensaver (any key exits)
  omarchy theme bg next            NERV HUD wallpaper (plays its boot intro at login)

  Optional SEELE logo on the disk-unlock boot screen (needs your password):
    sudo ~/.local/share/nerv-unit-01/seele-splash/install.sh

  Undo everything:  ~/.local/share/nerv-unit-01/uninstall.sh
  Backup of what was replaced: $BK
EOF
