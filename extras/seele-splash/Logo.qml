import QtQuick

// SEELE council ring for the Omarchy 4.6 boot splash (omarchy-splash).
// Drop-in replacement for the packaged ui/Logo.qml: Splash.qml still sets
// width, height, color and anchors.centerIn, and places the unlock field 40px
// under this item. The box is shifted down so the ring sits above it at full
// size with the field (and progress bar) just below the ring.
// Installed into the initramfs by /etc/initcpio/install/eva-seele-splash.
Item {
  id: logo

  property color color

  width: 810
  height: 190

  readonly property real screenHeight: parent ? parent.height : 1080
  // Ring size: full 860px when it fits, leaving room for the field below.
  readonly property real ringSize: Math.max(200, Math.min(860, screenHeight - 220))
  // Ring + 40px gap + 48px field, centred on the screen.
  readonly property real blockTop: (screenHeight - (ringSize + 88)) / 2

  // The box's bottom edge is where the ring ends; the field follows it.
  anchors.verticalCenterOffset: blockTop + ringSize - height / 2 - screenHeight / 2

  Image {
    width: logo.ringSize
    height: logo.ringSize
    x: (logo.width - width) / 2
    y: logo.height - height
    source: Qt.resolvedUrl("seele.png")
    sourceSize.width: 860
    sourceSize.height: 860
    fillMode: Image.PreserveAspectFit
    smooth: true
  }
}
