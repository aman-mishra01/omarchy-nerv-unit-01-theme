import QtQuick

// Full-screen EVA-style title card: hard cut to black, heavy condensed serif
// in paper white. Shown by NervHud for a few seconds every so often.
Rectangle {
  id: card

  property Item hud
  readonly property real u: hud.u
  property int index: 0

  readonly property var cards: [
    { small: "EPISODE:00", jp: "操縦者、不在", en: "THE PILOT IS AWAY" },
    { small: "INTERMISSION", jp: "待機、継続", en: "STANDBY MODE" },
    { small: "EPISODE:26'", jp: "世は全て事も無し", en: "ALL'S RIGHT WITH THE WORLD" },
    { small: "EPISODE:01", jp: "画面、休眠", en: "THE SCREEN SLEEPS" }
  ]
  readonly property var c: cards[index % cards.length]

  color: "black"
  visible: false

  Item {
    id: block
    width: 1100 * card.u
    height: 420 * card.u
    anchors.centerIn: parent
    anchors.horizontalCenterOffset: -60 * card.u

    Text {
      id: small
      x: 0
      y: 0
      text: card.c.small
      font.family: card.hud.serif
      font.pixelSize: 40 * card.u
      font.weight: Font.Black
      color: card.hud.paper
      transform: Scale { xScale: 0.86 }
    }
    Text {
      id: jp
      y: 62 * card.u
      text: card.c.jp
      font.family: card.hud.serifJp
      font.pixelSize: 150 * card.u
      font.weight: Font.Black
      color: card.hud.paper
      transform: Scale { xScale: 0.80 }
    }
    Text {
      y: 268 * card.u
      text: card.c.en
      font.family: card.hud.serif
      font.pixelSize: 66 * card.u
      font.weight: Font.Black
      color: card.hud.paper
      transform: Scale { xScale: 0.78 }
    }
  }
}
