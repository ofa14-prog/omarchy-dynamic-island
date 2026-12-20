import QtQuick
import QtQuick.Effects
import "../components"

// The launch shortcuts as a hand of playing cards fanned along the top of a
// circle, the front card upright in the middle and the others tipping away
// to the sides and dropping out of the bottom edge. The wheel (or a sideways
// drag, or the arrow keys) turns the hand: the cards slide along the arc on
// a spring. Each card is colored from its app's own icon (the two strongest
// hues of the logo) and carries the mark large on a disc of light, its name
// below. Hover lifts a card, a press sinks it, a launch lifts it out of the
// hand with a sweep of light. An app with an open window has a small light
// under its name. Cards are chosen in ShortcutPicker (the Edit button).
Item {
  id: deck

  property var island
  property bool shown: true

  readonly property var items: island.shortcuts
  readonly property int count: items.length

  // Card (a playing card's proportions, about 1 : 1.45) and arc.
  readonly property int cardW: Math.round(Math.min(124, width * 0.255))
  readonly property int cardH: Math.round(cardW * 1.45)
  readonly property int disc: Math.round(cardW * 0.76)
  readonly property real radius: width * 0.72
  // Neighbours overlap by about a fifth of a card, so the hand never shows
  // a gap, at rest or while it turns.
  readonly property real step: 16.5                         // degrees between cards
  readonly property real tilt: 0.5                          // card rotation per degree of arc
  readonly property int topPad: 12                          // room to rise
  // The front card shows down to a little under its name and runs on past
  // the island's bottom edge; the ones beside it drop further out.
  implicitHeight: topPad + Math.round(cardW * 1.22)

  // The hand is endless: past the last card comes the first again, so
  // both sides are always full (a short list repeats). `pos` is the turn,
  // unbounded, as a float, following `goal` on a spring; the card in front
  // is `pos` modulo the count.
  property real goal: Math.max(0, Math.floor((count - 1) / 2))
  property real pos: goal
  Behavior on pos {
    enabled: !Theme.reduceMotion && !drag.active
    SpringAnimation { spring: 3.4; damping: 0.42; epsilon: 0.002 }
  }
  function turn(delta) { goal = Math.round(goal) + delta }
  function wrap(i) { return count > 0 ? ((i % count) + count) % count : 0 }
  readonly property int frontIndex: wrap(Math.round(pos))
  // Card slots around the front one, each showing whichever card is there.
  readonly property int reach: 4

  // Dealt out when the page opens: the cards start stacked in the middle,
  // low, and fan out to their places.
  property real deal: 1
  onShownChanged: if (shown) dealIn.restart()
  NumberAnimation {
    id: dealIn
    target: deck; property: "deal"
    from: Theme.reduceMotion ? 1 : 0; to: 1
    duration: Theme.ms(680)
    easing.type: Easing.OutBack; easing.overshoot: 0.7
  }

  // Colors per icon, worked out once.
  property var palette: ({})
  function setPalette(url, colors) {
    var next = {}
    for (var k in palette) next[k] = palette[k]
    next[url] = colors
    palette = next
  }

  // The two most vivid, clearly different hues of an icon's pixels
  // (RGBA bytes), weighted by how saturated, bright and opaque they are.
  function extract(data) {
    var bins = []
    for (var b = 0; b < 12; b++) bins.push({ w: 0, r: 0, g: 0, bl: 0 })
    var gray = { w: 0, r: 0, g: 0, bl: 0 }
    for (var i = 0; i < data.length; i += 4) {
      var a = data[i + 3] / 255
      if (a < 0.5) continue
      var r = data[i] / 255, g = data[i + 1] / 255, bl = data[i + 2] / 255
      var c = Qt.rgba(r, g, bl, 1)
      var sat = c.hsvSaturation, val = c.hsvValue
      if (sat < 0.2 || val < 0.15) {
        gray.w += a; gray.r += r * a; gray.g += g * a; gray.bl += bl * a
        continue
      }
      var w = a * (0.35 + sat) * (0.4 + val)
      var bin = bins[Math.floor(Math.max(0, c.hsvHue) * 12) % 12]
      bin.w += w; bin.r += r * w; bin.g += g * w; bin.bl += bl * w
    }
    var order = bins.map((x, k) => ({ x: x, k: k })).filter(o => o.x.w > 0).sort((p, q) => q.x.w - p.x.w)
    function col(x) { return Qt.rgba(x.r / x.w, x.g / x.w, x.bl / x.w, 1) }
    if (!order.length) {
      var gc = gray.w > 0 ? col(gray) : Qt.rgba(0.5, 0.5, 0.55, 1)
      return { a: gc, b: gc, mono: true }
    }
    var first = order[0], second = null
    for (var j = 1; j < order.length; j++) {
      var d = Math.abs(order[j].k - first.k); d = Math.min(d, 12 - d)
      if (d >= 2 && order[j].x.w > first.x.w * 0.12) { second = order[j]; break }
    }
    return { a: col(first.x), b: second ? col(second.x) : col(first.x), mono: false }
  }

  // Card body from a logo color: deep and rich on the dark island, a light
  // tint on the white one. Hue kept, saturation and brightness set.
  function tone(c, deep, mono) {
    var h = Math.max(0, c.hsvHue), s = mono ? 0.06 : c.hsvSaturation
    if (Theme.light) return Qt.hsva(h, Math.min(0.32, s * 0.45), deep ? 0.86 : 0.97, 1)
    return Qt.hsva(h, Math.min(0.85, Math.max(mono ? 0 : 0.45, s)), deep ? 0.2 : 0.46, 1)
  }

  // ---- input
  WheelHandler {
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    property real acc: 0
    onWheel: event => {
      var d = Math.abs(event.angleDelta.y) >= Math.abs(event.angleDelta.x) ? -event.angleDelta.y : event.angleDelta.x
      acc += d
      while (acc >= 90) { deck.turn(1); acc -= 120 }
      while (acc <= -90) { deck.turn(-1); acc += 120 }
      event.accepted = true
    }
  }
  DragHandler {
    id: drag
    target: null
    xAxis.enabled: true
    yAxis.enabled: false
    property real startPos: 0
    onActiveChanged: {
      if (active) startPos = deck.pos
      else deck.goal = Math.round(deck.pos)
    }
    onTranslationChanged: if (active) {
      var perCard = deck.radius * deck.step * Math.PI / 180
      deck.pos = startPos - translation.x / perCard
    }
  }
  Keys.onLeftPressed: turn(-1)
  Keys.onRightPressed: turn(1)
  activeFocusOnTab: true
  Accessible.role: Accessible.List
  Accessible.name: I18n.t("Kısayollar")

  // ---- the hand
  // It runs past the page's margins to the island's own edges and bottom
  // (as cards held below the table's edge), clipped to the island's rounded
  // bottom corners, a hair inside its rim.
  readonly property real bleedX: island ? Math.max(0, (island.expandedW - width) / 2) - 1.5 : 0
  readonly property real bleedBottom: 18.5
  readonly property real cornerR: island ? Math.max(0, island.targetR - 1.5) : 0
  Rectangle {
    id: handMask
    x: hand.x; y: hand.y
    width: hand.width; height: hand.height
    visible: false
    layer.enabled: true
    color: "white"
    antialiasing: true
    bottomLeftRadius: deck.cornerR
    bottomRightRadius: deck.cornerR
  }
  Item {
    id: hand
    x: -deck.bleedX
    width: deck.width + deck.bleedX * 2
    height: deck.height + deck.bleedBottom
    clip: true
    layer.enabled: true
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: handMask
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
    }

    Repeater {
      model: deck.count > 0 ? deck.reach * 2 + 1 : 0
      delegate: Item {
        id: card
        required property int index
        // Slot k sits k cards from the turn's whole part; as the turn passes
        // a whole number every slot moves on by one card, in step, so the
        // motion stays continuous.
        readonly property int k: index - deck.reach
        readonly property real base: Math.floor(deck.pos)
        readonly property real offset: k - (deck.pos - base)
        readonly property int cardIndex: deck.wrap(base + k)
        readonly property var item: deck.items[cardIndex] || ({})
        readonly property real angle: offset * deck.step * deck.deal
        readonly property real rad: angle * Math.PI / 180
        readonly property real far: Math.abs(offset)
        readonly property real front: Math.max(0, 1 - far)
        readonly property string iconUrl: item.image ? item.image : ""
        readonly property var colors: iconUrl ? deck.palette[iconUrl] : null
        readonly property bool hovered: mouse.containsMouse

        width: deck.cardW
        height: deck.cardH
        // On the arc: centred at the top of the circle, sliding down its
        // sides; dealt from below.
        x: hand.width / 2 + deck.radius * Math.sin(rad) - width / 2
        y: deck.topPad + deck.radius * (1 - Math.cos(rad)) - lift + (1 - deck.deal) * 40
        rotation: angle * deck.tilt
        transformOrigin: Item.Center
        z: 100 - Math.round(far * 10) + (hovered ? 50 : 0)
        visible: far < 3.6
        opacity: Math.max(0, Math.min(1, (3.6 - far) / 0.5)) * Math.min(1, deck.deal * 1.6)

        property real launch: 0
        property real lift: (hovered ? 9 : 0) + launch * 18
        Behavior on lift {
          enabled: !Theme.reduceMotion
          SpringAnimation { spring: 4.2; damping: 0.4; epsilon: 0.05 }
        }
        scale: (mouse.pressed ? 0.96 : 1) * (1 + launch * 0.05)
        Behavior on scale {
          enabled: !Theme.reduceMotion
          SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
        }

        // Soft shadow under the card, deeper when it rises.
        Rectangle {
          anchors.fill: body
          anchors.topMargin: 8 + card.lift * 0.4
          anchors.bottomMargin: -6 - card.lift * 0.4
          anchors.leftMargin: 4
          anchors.rightMargin: 4
          radius: body.radius + 4
          color: Qt.rgba(0, 0, 0, Theme.light ? 0.12 : 0.5)
          opacity: 0.55 + card.front * 0.25 + (card.hovered ? 0.2 : 0)
        }

        Rectangle {
          id: body
          anchors.fill: parent
          radius: Math.round(deck.cardW * 0.15)
          readonly property color topColor: card.item.tone ? deck.tone(Qt.color(card.item.tone), false, false)
            : card.colors ? deck.tone(card.colors.a, false, card.colors.mono) : Theme.fill
          readonly property color bottomColor: card.item.tone ? deck.tone(Qt.color(card.item.tone), true, false)
            : card.colors ? deck.tone(card.colors.b, true, card.colors.mono) : Theme.fill
          gradient: Gradient {
            GradientStop { position: 0.0; color: body.topColor; Behavior on color { ColorAnimation { duration: Theme.ms(260) } } }
            GradientStop { position: 0.85; color: body.bottomColor; Behavior on color { ColorAnimation { duration: Theme.ms(260) } } }
          }
          border.width: 1
          border.color: Theme.light ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, card.hovered ? 0.22 : 0.13)
          Behavior on border.color { ColorAnimation { duration: Theme.ms(140) } }

          // A gloss across the top, as on a laminated card.
          Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
              GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, Theme.light ? 0.5 : 0.14) }
              GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, 0) }
            }
          }

          // The mark, large, on a disc of light.
          Rectangle {
            id: discItem
            width: deck.disc; height: width; radius: width / 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((deck.cardW - deck.disc) / 2)
            color: Theme.light ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, card.hovered ? 0.14 : 0.1)
            border.width: 1
            border.color: Theme.light ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.08)
            Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
            Icon {
              anchors.centerIn: parent
              size: Math.round(deck.disc * 0.56)
              source: card.iconUrl
              name: card.iconUrl ? "" : (card.item.icon || "arrow-up-right")
              color: Theme.fg
              scale: card.hovered ? 1.06 : 1
              Behavior on scale {
                enabled: !Theme.reduceMotion
                SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
              }
            }
          }

          Label {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.top: discItem.bottom
            anchors.topMargin: 8
            horizontalAlignment: Text.AlignHCenter
            text: card.item.label || ""
            font.pixelSize: 13
            strong: true
          }

          // Open: a small light under the name, breathing.
          Rectangle {
            visible: deck.island.isOpen(card.item)
            anchors.horizontalCenter: parent.horizontalCenter
            y: discItem.y + discItem.height + 30
            width: 14; height: 3; radius: 1.5
            color: Theme.fg
            SequentialAnimation on opacity {
              running: parent.visible && deck.shown && !Theme.reduceMotion
              loops: Animation.Infinite
              NumberAnimation { from: 0.45; to: 1; duration: 900; easing.type: Easing.InOutSine }
              NumberAnimation { from: 1; to: 0.45; duration: 900; easing.type: Easing.InOutSine }
            }
          }

          // Launch: a band of light sweeps across the card.
          Item {
            anchors.fill: parent
            clip: true
            visible: shine.x > -shine.width && shine.x < parent.width
            Rectangle {
              id: shine
              x: -width * 2
              y: -30
              width: 34
              height: parent.height + 60
              rotation: 18
              gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.5) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
              }
            }
          }
        }

        // Colors: the icon is drawn small, off screen, and its pixels read.
        Canvas {
          id: sampler
          width: 20; height: 20
          opacity: 0
          enabled: false
          visible: card.iconUrl !== "" && deck.palette[card.iconUrl] === undefined
          renderStrategy: Canvas.Immediate
          // Icon paths are plain file paths: the Canvas needs a URL.
          property string url: !visible ? ""
            : card.iconUrl.indexOf("/") === 0 ? "file://" + card.iconUrl.split("%").join("%25").split("#").join("%23").split("?").join("%3F")
            : card.iconUrl
          onUrlChanged: if (url) { if (isImageLoaded(url)) requestPaint(); else loadImage(url) }
          onImageLoaded: requestPaint()
          onPaint: {
            if (!url || !isImageLoaded(url)) return
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.drawImage(url, 0, 0, width, height)
            var px = ctx.getImageData(0, 0, width, height).data
            deck.setPalette(card.iconUrl, deck.extract(px))
          }
        }

        SequentialAnimation {
          id: launchAnim
          ParallelAnimation {
            NumberAnimation { target: card; property: "launch"; to: 1; duration: Theme.ms(170); easing.type: Easing.OutCubic }
            NumberAnimation { target: shine; property: "x"; from: -shine.width * 2; to: deck.cardW + shine.width; duration: Theme.ms(340); easing.type: Easing.InOutQuad }
          }
          ScriptAction { script: deck.island.runShortcut(card.item) }
          PauseAnimation { duration: 200 }
          NumberAnimation { target: card; property: "launch"; to: 0; duration: 10 }
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          acceptedButtons: Qt.LeftButton
          onClicked: {
            // A side card comes to the front first; the front card launches.
            if (Math.abs(card.offset) > 0.5) { deck.goal = Math.round(deck.pos + card.offset); return }
            if (launchAnim.running) return
            if (Theme.reduceMotion) deck.island.runShortcut(card.item)
            else launchAnim.restart()
          }
        }
        Accessible.role: Accessible.Button
        Accessible.name: card.item.label || I18n.t("Kısayol")
        Accessible.onPressAction: deck.island.runShortcut(card.item)
      }
    }
  }
}
