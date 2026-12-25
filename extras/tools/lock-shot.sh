#!/bin/bash
# Render a lock-screen LockView.qml OFFSCREEN (nothing appears on the desktop)
# and save a PNG, with the current theme. For checking the SEELE lock.
#
# usage: lock-shot.sh <LockView.qml> <out.png> [WxH] [state]
#   WxH    logical size, default 1536x864 (1920x1080 at scale 1.25)
#   state  idle | typing | checking | denied   (default idle)
# LOCKSHOT_THEME=<theme dir> renders against that theme instead of the
# current one (through a throwaway HOME), so a theme can be checked before
# it is applied.
set -uo pipefail
view=$(realpath "$1"); out=$(realpath -m "$2"); size=${3:-1536x864}; state=${4:-idle}
w=${size%x*}; h=${size#*x}
case $state in
  idle)     props='{}' ;;
  typing)   props='{"passwordText":"hunter2hunter"}' ;;
  checking) props='{"authenticatingPassword":true}' ;;
  denied)   props='{"failureMessage":"Wrong password","failedAttempts":2}' ;;
  *) echo "unknown state $state" >&2; exit 2 ;;
esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/config"
for item in "$OMARCHY_PATH"/shell/*; do
  [[ $(basename "$item") == "shell.qml" ]] || ln -s "$item" "$work/config/$(basename "$item")"
done
url=$(jq -Rn --arg p "$view" '"file://" + ($p | split("/") | map(@uri) | join("/"))')
shot=$(jq -Rn --arg p "$out" '$p')
cat > "$work/config/shell.qml" <<QML
import QtQuick
import Quickshell
import qs.Commons
ShellRoot {
  id: root
  property var view
  property int step: 0
  FloatingWindow {
    id: win
    implicitWidth: $w
    implicitHeight: $h
    color: "black"
    Item { id: host; anchors.fill: parent }
  }
  Timer {
    interval: 900; repeat: true; running: true
    onTriggered: {
      if (root.step === 0) {
        var c = Qt.createComponent($url)
        if (c.status !== Component.Ready) { console.log("SHOT_ERROR " + c.errorString()); Qt.quit(); return }
        var bg = ""
        root.view = c.createObject(host, { backgroundPath: "$HOME/.local/state/omarchy/current/background", width: $w, height: $h })
        if (!root.view) { console.log("SHOT_ERROR create: " + c.errorString()); Qt.quit(); return }
        var p = $props
        for (var k in p) root.view[k] = p[k]
      } else if (root.step === 3) {
        host.grabToImage(function(r) { r.saveToFile($shot); console.log("SHOT_SAVED"); Qt.quit() })
      }
      root.step++
    }
  }
}
QML
run_home=$HOME
if [[ -n ${LOCKSHOT_THEME:-} ]]; then
  run_home=$work/home
  mkdir -p "$run_home/.local/state/omarchy/current"
  ln -s "$(realpath "$LOCKSHOT_THEME")" "$run_home/.local/state/omarchy/current/theme"
  ln -s "$HOME/.local/state/omarchy/current/background" "$run_home/.local/state/omarchy/current/background"
  ln -s "$HOME/.config" "$run_home/.config"
  ln -s "$HOME/.local/share" "$run_home/.local/share"
fi
HOME=$run_home QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE= \
  timeout 25 quickshell -p "$work/config" --no-color >"$work/log" 2>&1 </dev/null
grep -E "SHOT_|WARN|ERROR" "$work/log" | grep -vE "Hyprland|hyprland|socket" | sed -E 's/\x1b\[[0-9;]*m//g' | head -20
[[ -s $out ]] && echo "saved $out"
