import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// NERV // Unit-01 screensaver (nerv-unit-01 theme, Dec 25 2026).
//
// Run by ~/.local/bin/nerv-launch-screensaver as its own Quickshell instance,
// named org.omarchy.screensaver so the idle service's stop command finds it.
// One overlay layer per monitor draws NervHud. Like the stock screensaver it
// ends on any key, click, scroll or real mouse movement, and it also ends as
// soon as the lock screen is up, so it never keeps drawing under the lock.
ShellRoot {
  id: root

  // Ignore the pointer for a moment: mapping the overlay can nudge it.
  property bool armed: false
  property bool leaving: false

  function leave(why) {
    if (leaving) return
    leaving = true
    console.log("nerv-screensaver: exit (" + why + ")")
    Qt.quit()
  }

  Timer { interval: 1200; running: true; onTriggered: root.armed = true }

  Process {
    id: lockProbe
    command: ["omarchy-shell", "lock", "isLocked"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "").trim() === "true") root.leave("locked")
    }
  }
  Timer {
    interval: 2000
    repeat: true
    running: true
    onTriggered: if (!lockProbe.running) lockProbe.running = true
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData

      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "org.omarchy.screensaver"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      color: "black"

      NervHud {
        anchors.fill: parent
        running: !root.leaving
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        acceptedButtons: Qt.AllButtons
        property real sx: -1
        property real sy: -1
        onPositionChanged: function(mouse) {
          if (!root.armed || sx < 0) { sx = mouse.x; sy = mouse.y; return }
          if (Math.abs(mouse.x - sx) + Math.abs(mouse.y - sy) > 24) root.leave("mouse")
        }
        onPressed: root.leave("click")
        onWheel: root.leave("wheel")
      }

      Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(event) {
          event.accepted = true
          root.leave("key")
        }
      }
    }
  }
}
