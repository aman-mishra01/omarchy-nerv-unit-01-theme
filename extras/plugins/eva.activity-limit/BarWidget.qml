import QtQuick
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// EVA activity limit (活動限界): the laptop battery as Unit-01's power supply.
// Drawn as a NERV status tag: plugged in, [UMBILICAL] and the charge; on battery,
// [INTERNAL] and a countdown of the time left, in the accent colour, the warning
// colour under 30% and blinking urgent under 15%, with a five-cell gauge. Tag
// colours come from [nerv] in the theme's shell.toml, else the palette, so the
// widget suits any theme. Click for details.
BarWidget {
  id: root
  moduleName: "eva.activity-limit"
  visible: root.present
  implicitWidth: root.present ? button.implicitWidth : 0
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property var device: UPower.displayDevice
  // Plain (not readonly) so `omarchy agent look plugin --set` can show any state.
  property bool present: !!(device && device.isPresent)
  property bool internal: present && UPower.onBattery
  property int percent: present ? Math.round(device.percentage * 100) : 0
  property real remaining: 0
  property real toFull: present && !internal ? device.timeToFull : 0
  property bool fullyCharged: present && device.state === UPowerDeviceState.FullyCharged

  // UPower re-estimates every half minute or so; count down in between.
  property real estimate: 0
  property real estimateAt: 0
  property bool blink: false
  property bool popupOpen: false

  readonly property bool critical: internal && percent <= 15
  // Value colour: EVA green, [nerv] tone-low (else the warning colour) under 30%, urgent under 15%.
  readonly property color tone: !internal ? Commons.Color.accent
    : (critical ? Commons.Color.urgent : (percent <= 30 ? nervColor("tone-low", Commons.Color.warning) : Commons.Color.accent))
  // Tag colour: [nerv] tag-internal / tag-umbilical in the theme's shell.toml, else the palette.
  readonly property color tagColor: internal
    ? (critical ? Commons.Color.urgent : nervColor("tag-internal", Commons.Color.warning))
    : nervColor("tag-umbilical", bar ? bar.barForeground : Commons.Color.foreground)
  readonly property int cells: Math.max(0, Math.min(5, Math.ceil(percent / 20)))

  function nervColor(key, fallback) {
    var v = Commons.Color.pick("nerv." + key, "")
    return v === "" ? fallback : Commons.Color.flatColor(v, fallback)
  }

  function close() { popupOpen = false }

  function clock(seconds) {
    if (!(seconds > 0)) return "--:--:--"
    var s = Math.floor(seconds)
    var h = Math.floor(s / 3600)
    var m = Math.floor((s % 3600) / 60)
    var r = s % 60
    return h + ":" + (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
  }

  function sync() {
    estimate = internal && device ? device.timeToEmpty : 0
    estimateAt = Date.now()
    remaining = estimate > 0 ? estimate : 0
  }

  function tick() {
    if (estimate > 0) remaining = Math.max(0, estimate - (Date.now() - estimateAt) / 1000)
    blink = critical ? !blink : false
  }

  Connections {
    target: root.device
    ignoreUnknownSignals: true
    function onTimeToEmptyChanged() { root.sync() }
  }
  onInternalChanged: sync()
  Component.onCompleted: sync()

  // Runs only while on battery: the countdown is the only thing that moves.
  Timer {
    interval: 1000
    repeat: true
    running: root.internal && root.visible
    onTriggered: root.tick()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // The label is drawn by tagRow below; text stays set for the button's own bookkeeping.
    text: root.internal ? strings.t("bar.internal").arg(root.clock(root.remaining)) : strings.t("bar.umbilical")
    labelVisible: false
    hasVisualContent: true
    fixedWidth: tagRow.implicitWidth + button.scaledHorizontalMargin * 2
    foreground: root.tone
    tooltipText: root.internal
      ? strings.t("tooltip.internal").arg(root.percent).arg(root.clock(root.remaining))
      : strings.t("tooltip.umbilical").arg(root.percent)
    onPressed: function(mouseButton) { root.popupOpen = !root.popupOpen }

    // NERV status tag: [INTERNAL] 2:17:40 ▮▮▮▮▯  or  [UMBILICAL] 97% ▮▮▮▮▮
    Row {
      id: tagRow
      anchors.centerIn: parent
      spacing: Style.spaceReal(5)
      opacity: root.blink ? 0.35 : 1

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: tagText.implicitWidth + Style.spaceReal(8)
        height: tagText.implicitHeight + Style.spaceReal(1)
        radius: Style.spaceReal(1.5)
        color: Qt.rgba(root.tagColor.r, root.tagColor.g, root.tagColor.b, root.critical ? 0.9 : 0.14)
        border.width: 1
        border.color: Qt.rgba(root.tagColor.r, root.tagColor.g, root.tagColor.b, 0.85)

        Text {
          id: tagText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: root.internal ? strings.t("bar.tag.internal") : strings.t("bar.tag.umbilical")
          color: root.critical ? Commons.Color.background : root.tagColor
          font.family: button.fontFamily
          font.pixelSize: Math.round(button.fontSize * 0.74)
          font.bold: true
          font.letterSpacing: 1
        }
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: root.internal ? root.clock(root.remaining) : root.percent + "%"
        color: root.tone
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
        font.bold: true
      }

      Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Repeater {
          model: 5
          delegate: Rectangle {
            required property int index
            width: Style.spaceReal(3)
            height: Style.spaceReal(9)
            radius: 0.5
            color: index < root.cells ? root.tone
              : Qt.rgba(Commons.Color.muted.r, Commons.Color.muted.g, Commons.Color.muted.b, 0.45)
          }
        }
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(270))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: strings.t("popup.title").toUpperCase()
        color: root.tone
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
        font.letterSpacing: 2
      }

      // Ten-cell gauge.
      Row {
        spacing: Style.space(3)
        Repeater {
          model: 10
          delegate: Rectangle {
            required property int index
            width: Style.space(22)
            height: Style.space(10)
            radius: 1
            color: root.percent > index * 10
              ? root.tone
              : Qt.rgba(Commons.Color.muted.r, Commons.Color.muted.g, Commons.Color.muted.b, 0.35)
          }
        }
      }

      Repeater {
        model: [
          [strings.t("popup.source"), root.internal ? strings.t("popup.internal") : strings.t("popup.umbilical")],
          [strings.t("popup.charge"), root.percent + "%"],
          root.internal
            ? [strings.t("popup.remaining"), root.remaining > 0 ? root.clock(root.remaining) : strings.t("popup.estimating")]
            : [strings.t("popup.toFull"), root.fullyCharged || root.percent >= 100 ? strings.t("popup.full")
                : (root.toFull > 0 ? root.clock(root.toFull) : strings.t("popup.estimating"))]
        ]
        delegate: Item {
          required property var modelData
          width: column.width
          height: rowLabel.implicitHeight
          Text {
            id: rowLabel
            textFormat: Text.PlainText
            text: modelData[0]
            color: Commons.Color.popups.text
            opacity: 0.7
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
          Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: modelData[1]
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: true
          }
        }
      }
    }
  }
}
