#!/bin/bash
# NERV // Unit-01 for Omarchy: undo extras/install.sh.
#
# usage: ~/.local/share/nerv-unit-01/uninstall.sh [backup-dir] [--yes]
#   backup-dir  one of ~/.local/share/nerv-unit-01/backup-*; default: the newest
#
# Files the installer created are deleted, files it replaced are copied back
# from the backup. Files it only appended to (~/.bashrc, hyprland.lua,
# tmux.conf, kitty.conf) lose just the marked NERV lines, so later edits of
# yours stay; their full pre-install copies are still in the backup.
# shell.json keeps your other settings: only the NERV plugins and bar widgets
# are taken out again (Omarchy's own lock, idle, workspaces and clock return).
# The optional SEELE boot logo has its own uninstaller:
#   sudo ~/.local/share/nerv-unit-01/seele-splash/uninstall.sh   (run it first)
set -uo pipefail

SHARE=$HOME/.local/share/nerv-unit-01
BK="" yes=false
for a in "$@"; do
  case $a in
    --yes | -y) yes=true ;;
    -h | --help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) BK=$a ;;
  esac
done
[[ -n $BK ]] || BK=$(ls -d "$SHARE"/backup-* 2>/dev/null | sort | tail -1)
[[ -n $BK && -f $BK/installed.txt ]] || { echo "No NERV install backup found in $SHARE." >&2; exit 1; }

echo "Undoing the NERV // Unit-01 install recorded in $BK"
if ! $yes; then
  read -r -p "Continue? [y/N] " ok
  [[ $ok == [yY]* ]] || { echo "Nothing changed."; exit 0; }
fi
if [[ -f /etc/initcpio/install/eva-seele-splash ]]; then
  echo "Note: the SEELE boot logo is still installed; remove it with"
  echo "  sudo $SHARE/seele-splash/uninstall.sh   (before this script deletes it)"
  $yes || { read -r -p "Continue anyway? [y/N] " ok; [[ $ok == [yY]* ]] || exit 0; }
fi

was_new() { grep -qxF "new $1" "$BK/installed.txt"; }

# 1. Marked line edits (whole-file restores would undo your later changes).
[[ -f ~/.bashrc ]] && sed -i '/^# >>> nerv-unit-01 greeting >>>$/,/^# <<< nerv-unit-01 greeting <<<$/d' ~/.bashrc
# hyprland.lua + nerv.lua: only installs from before the HUD screensaver have them.
if [[ -f ~/.config/hypr/hyprland.lua ]] && grep -q '^require("hypr.nerv")  -- nerv-unit-01:' ~/.config/hypr/hyprland.lua; then
  sed -i '/^require("hypr.nerv")  -- nerv-unit-01:/d' ~/.config/hypr/hyprland.lua
  grep -q 'NERV (nerv-unit-01 theme) window rules' ~/.config/hypr/nerv.lua 2>/dev/null && rm -f ~/.config/hypr/nerv.lua
fi
[[ -f ~/.config/tmux/tmux.conf ]] && sed -i '/^# nerv-unit-01: theme status line/{N;d}' ~/.config/tmux/tmux.conf
[[ -f ~/.config/kitty/kitty.conf ]] && sed -i '/^# nerv-unit-01: EVA tab titles/{N;d}' ~/.config/kitty/kitty.conf

# 2. shell.json: take out only the plugins and widgets this install added.
sj=$HOME/.config/omarchy/shell.json
if [[ -f $sj ]]; then
  added=()
  for p in eva.lock eva.idle eva.workspaces eva.clock eva.activity-limit eva.icon-colors; do
    was_new "$HOME/.config/omarchy/plugins/$p" && added+=("$p")
  done
  if (( ${#added[@]} )); then
    ids=$(printf '%s\n' "${added[@]}" | jq -R . | jq -s .)
    jq --argjson ids "$ids" '
      (if (.plugins | type) == "array" then .plugins |= map(select((.id // "") as $i | $ids | index($i) | not)) else . end)
      | .bar.layout |= map_values(if type == "array" then
          map(if .id == "eva.workspaces" and ($ids | index("eva.workspaces")) then .id = "omarchy.workspaces"
              elif .id == "eva.clock" and ($ids | index("eva.clock")) then .id = "omarchy.clock"
              else . end)
          | map(select((.id // "") as $i | ["eva.activity-limit", "eva.icon-colors"] | index($i) | not or ($ids | index($i) | not)))
        else . end)' "$sj" >"$sj.nerv" && mv "$sj.nerv" "$sj"
  fi
fi

[[ -f $BK/hid-battery ]] && omarchy bar put omarchy.power --section right >/dev/null 2>&1

# 3. Files: delete what was new, restore what was replaced.
while read -r kind path; do
  case "$path" in
    "$HOME/.bashrc" | "$HOME/.config/hypr/hyprland.lua" | "$HOME/.config/tmux/tmux.conf" | \
    "$HOME/.config/kitty/kitty.conf" | "$HOME/.config/omarchy/shell.json") continue ;;
  esac
  [[ $path == "$HOME"/* ]] || continue
  rel=${path#"$HOME"/}
  if [[ $kind == new ]]; then
    rm -rf -- "$path"
  elif [[ $kind == replaced && -e $BK/files/$rel ]]; then
    rm -rf -- "$path"
    mkdir -p "$(dirname "$path")"
    cp -a "$BK/files/$rel" "$path"
  fi
done <"$BK/installed.txt"

# 4. Previous theme and wallpaper, then reload.
hyprctl reload >/dev/null 2>&1 || true
prev=$(cat "$BK/theme.name" 2>/dev/null || true)
if [[ -n $prev && -d $HOME/.config/omarchy/themes/$(echo "$prev" | tr '[:upper:]' '[:lower:]' | tr ' ' '-') || -n $prev && -d ${OMARCHY_PATH:-/usr/share/omarchy}/themes/$(echo "$prev" | tr '[:upper:]' '[:lower:]' | tr ' ' '-') ]]; then
  omarchy theme set "$prev" >/dev/null 2>&1 || true
  bg=$(cat "$BK/background.path" 2>/dev/null || true)
  [[ -n $bg && -f $bg ]] && omarchy theme bg set "$bg" >/dev/null 2>&1 || true
else
  echo "Previous theme '$prev' not found: pick one with Super + Ctrl + Shift + Space or 'omarchy theme set <name>'."
fi
omarchy restart shell >/dev/null 2>&1 || true
echo "Done. The backup stays in $BK; delete ~/.local/share/nerv-unit-01 when you no longer need it."
