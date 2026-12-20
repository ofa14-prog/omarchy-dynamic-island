import QtQuick
import "../components"

// Now playing, as a turntable. The record spins at 33⅓ while the music
// plays and runs down when it stops; its label is the artwork. The tone arm
// swings onto the record when the music starts and lifts off when it stops,
// and while it plays it travels in from the edge toward the label with the
// song. Drag the arm to seek; scroll over the record to scratch (±5 s).
// Beside it: the title in tall letters (it scrolls when too long), the
// artist, the time in the racing face, and the transport.
Page {
  id: page

  property var island
  readonly property var music: island.music
  // The island grows to fit the player list when it opens below the line.
  implicitHeight: page.pickerOpen && page.pickable ? Math.max(196, picker.y + picker.height + 10) : 196

  readonly property real fraction: scrubDragging ? scrubFraction
    : armDragging ? armFraction
    : seekHold.running ? heldFraction
    : music.length > 0 ? Math.max(0, Math.min(1, music.position / music.length)) : 0.35
  property bool scrubDragging: false
  property real scrubFraction: 0
  property bool armDragging: false
  property real armFraction: 0
  property real heldFraction: 0
  // After a seek the arm and the bar stay where they were dropped until the
  // player reports the new position.
  Timer { id: seekHold; interval: 600 }
  function seekTo(f) {
    if (!music.canSeek) return
    heldFraction = Math.max(0, Math.min(1, f))
    seekHold.restart()
    music.seek(heldFraction * music.length)
  }

  // ================================================================ turntable
  Item {
    id: deck
    Reveal { id: rvDeck; trigger: page.shown; dx: -40; dy: 0; fromScale: 0.8; fromRotation: -50; duration: 700 }
    transform: rvDeck.move
    width: 184
    height: 184
    anchors.verticalCenter: parent.verticalCenter

    readonly property real rr: 82                          // record radius
    readonly property point c: Qt.point(rr + 2, height / 2)

    // ---- the record
    Item {
      id: record
      x: deck.c.x - deck.rr; y: deck.c.y - deck.rr
      width: deck.rr * 2; height: deck.rr * 2

      // Degrees per second: 33⅓ rpm while playing; it spins up quickly and
      // runs down slowly, like a platter.
      property real spin: music.playing && page.shown ? 200 : 0
      Behavior on spin { NumberAnimation { duration: record.spin > 0 ? 1400 : 500; easing.type: Easing.OutCubic } }
      property real angle: 0
      FrameAnimation {
        running: page.shown && (record.spin > 0.5 || record.scratch !== 0) && !Theme.reduceMotion
        onTriggered: {
          record.angle = (record.angle + record.spin * frameTime + record.scratch) % 360
          record.scratch *= 0.8
          if (Math.abs(record.scratch) < 0.05) record.scratch = 0
        }
      }
      property real scratch: 0
      // Opening the page: the record is given a push.
      Connections {
        target: page
        function onShownChanged() { if (page.shown && !Theme.reduceMotion) record.scratch = 28 }
      }

      Item {
        anchors.fill: parent
        rotation: record.angle

        // Vinyl and its grooves, drawn once.
        Canvas {
          id: vinyl
          anchors.fill: parent
          readonly property color base: Qt.tint("#0b0b0d", Qt.rgba(music.accent.r, music.accent.g, music.accent.b, 0.10))
          onBaseChanged: requestPaint()
          onPaint: {
            var ctx = getContext("2d"), r = width / 2
            ctx.reset()
            ctx.fillStyle = base
            ctx.beginPath(); ctx.arc(r, r, r, 0, Math.PI * 2); ctx.fill()
            // Grooves: fine rings, a little brighter now and then, with the
            // smooth lead-in at the edge and a gap between tracks.
            for (var g = r - 4; g > r * 0.44; g -= 1.6) {
              var gap = Math.abs(g - r * 0.72) < 1.2 || Math.abs(g - r * 0.58) < 1.2
              ctx.strokeStyle = gap ? "rgba(255,255,255,0.0)" : "rgba(255,255,255," + (0.035 + 0.03 * Math.abs(Math.sin(g * 1.7))) + ")"
              ctx.lineWidth = 0.7
              ctx.beginPath(); ctx.arc(r, r, g, 0, Math.PI * 2); ctx.stroke()
            }
            ctx.strokeStyle = "rgba(255,255,255,0.10)"
            ctx.lineWidth = 1
            ctx.beginPath(); ctx.arc(r, r, r - 0.5, 0, Math.PI * 2); ctx.stroke()
          }
        }

        // The label: the artwork, round.
        Art {
          id: label
          anchors.centerIn: parent
          width: deck.rr * 0.86; height: width
          radius: width / 2
          source: music.artUrl
        }
        // A mark on the label, so the spin can be seen on plain artwork.
        Rectangle {
          x: parent.width / 2 - 1.5
          y: parent.height / 2 - label.height / 2 + 5
          width: 3; height: 9; radius: 1.5
          color: Qt.rgba(1, 1, 1, 0.55)
        }
      }

      // The light on the record stays where it is while the record turns.
      Canvas {
        anchors.fill: parent
        onPaint: {
          var ctx = getContext("2d"), r = width / 2
          ctx.reset()
          var g = ctx.createConicalGradient(r, r, -Math.PI / 4)
          g.addColorStop(0.00, "rgba(255,255,255,0.00)")
          g.addColorStop(0.08, "rgba(255,255,255,0.13)")
          g.addColorStop(0.16, "rgba(255,255,255,0.00)")
          g.addColorStop(0.50, "rgba(255,255,255,0.00)")
          g.addColorStop(0.58, "rgba(255,255,255,0.09)")
          g.addColorStop(0.66, "rgba(255,255,255,0.00)")
          g.addColorStop(1.00, "rgba(255,255,255,0.00)")
          ctx.fillStyle = g
          ctx.beginPath(); ctx.arc(r, r, r - 1, 0, Math.PI * 2)
          ctx.arc(r, r, r * 0.44, 0, Math.PI * 2, true)
          ctx.fill()
        }
      }
      // The spindle.
      Rectangle {
        anchors.centerIn: parent
        width: 9; height: 9; radius: 4.5
        color: "#d8d8dc"
        border.width: 1
        border.color: "#8a8a90"
      }

      // Scroll to scratch: the record jolts and the song jumps 5 s.
      WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
          var step = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
          if (step === 0) return
          record.scratch += step > 0 ? -14 : 14
          if (music.canSeek) page.seekTo((music.position + (step > 0 ? -5 : 5)) / music.length)
        }
      }
      TapHandler {
        onTapped: music.togglePlaying()
        cursorShape: Qt.PointingHandCursor
      }
      Accessible.role: Accessible.Button
      Accessible.name: music.playing ? I18n.t("Duraklat") : I18n.t("Oynat")
    }

    // ---- the tone arm
    // It pivots at the top right. Its angle puts the needle on the groove
    // for the song's progress: from the outer edge to the label.
    Item {
      id: arm
      readonly property point p: Qt.point(deck.c.x + deck.rr * 0.98, deck.c.y - deck.rr * 0.86)
      readonly property real len: deck.rr * 1.32
      // The angle whose needle sits at distance r from the record's centre.
      function angleFor(r) {
        var lo = 0, hi = 70
        for (var i = 0; i < 30; i++) {
          var m = (lo + hi) / 2, t = m * Math.PI / 180
          var sx = p.x - len * Math.sin(t), sy = p.y + len * Math.cos(t)
          if (Math.hypot(sx - deck.c.x, sy - deck.c.y) > r) lo = m; else hi = m
        }
        return (lo + hi) / 2
      }
      readonly property real outer: angleFor(deck.rr * 0.93)
      readonly property real inner: angleFor(deck.rr * 0.50)
      readonly property bool down: music.available && (music.playing || page.armDragging)
      readonly property real goal: down ? outer + (inner - outer) * page.fraction : -8
      property real angle: -8
      Binding on angle { value: arm.goal; when: page.armDragging }
      onGoalChanged: if (!page.armDragging) { armMove.to = goal; armMove.restart() }
      SpringAnimation { id: armMove; target: arm; property: "angle"; spring: 2.4; damping: 0.42; epsilon: 0.02 }
      // Opening the page, the arm swings in from beyond its rest.
      Connections {
        target: page
        function onShownChanged() { if (page.shown && !Theme.reduceMotion) { arm.angle = -34; armIn.restart() } }
      }
      Timer { id: armIn; interval: 260; onTriggered: { armMove.to = arm.goal; armMove.restart() } }
      // Lifted, the arm rises a little (the cartridge grows and its shadow
      // moves off).
      readonly property real lift: down ? 0 : 1
      property real liftShown: lift
      Behavior on liftShown { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }

      // Base and counterweight.
      Rectangle {
        x: arm.p.x - 15; y: arm.p.y - 15
        width: 30; height: 30; radius: 15
        color: Theme.light ? "#d9d9de" : "#2a2a2e"
        border.width: 1
        border.color: Theme.ink(0.25)
        Rectangle {
          anchors.centerIn: parent
          width: 12; height: 12; radius: 6
          color: Theme.light ? "#a0a0a8" : "#5a5a60"
        }
      }
      Item {
        x: arm.p.x; y: arm.p.y
        rotation: arm.angle
        // The arm hangs down from the pivot (+y); positive turns swing it
        // left, onto the record.
        Rectangle {        // counterweight
          x: -6; y: -22; width: 12; height: 16; radius: 3
          color: Theme.light ? "#8e8e96" : "#6a6a72"
        }
        Rectangle {        // shadow on the record
          x: -1.5 + 3 + arm.liftShown * 4; y: 4 + arm.liftShown * 3
          width: 3; height: arm.len - 10
          radius: 1.5
          color: Qt.rgba(0, 0, 0, 0.35)
        }
        Rectangle {        // the arm
          x: -1.75; y: 0
          width: 3.5; height: arm.len - 10
          radius: 1.75
          gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#f4f4f6" }
            GradientStop { position: 1; color: "#9c9ca4" }
          }
        }
        Rectangle {        // headshell
          id: head
          x: -6; y: arm.len - 14
          width: 12; height: 18; radius: 2.5
          rotation: 18
          scale: 1 + arm.liftShown * 0.08
          color: music.accent
          border.width: 1
          border.color: Qt.rgba(0, 0, 0, 0.35)
        }
      }

      // Drag the head to seek.
      MouseArea {
        id: armMouse
        readonly property real t: arm.angle * Math.PI / 180
        x: arm.p.x - arm.len * Math.sin(t) - 18
        y: arm.p.y + arm.len * Math.cos(t) - 22
        width: 36; height: 40
        enabled: music.canSeek
        hoverEnabled: true
        cursorShape: music.canSeek ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
        preventStealing: true
        function fractionAt(mx, my) {
          var q = mapToItem(deck, mx, my)
          var a = Math.atan2(-(q.x - arm.p.x), q.y - arm.p.y) * 180 / Math.PI
          return Math.max(0, Math.min(1, (a - arm.outer) / (arm.inner - arm.outer)))
        }
        onPressed: mouse => { page.armFraction = fractionAt(mouse.x, mouse.y); page.armDragging = true }
        onPositionChanged: mouse => { if (page.armDragging) page.armFraction = fractionAt(mouse.x, mouse.y) }
        onReleased: { page.seekTo(page.armFraction); page.armDragging = false }
        onCanceled: page.armDragging = false
        Accessible.role: Accessible.Slider
        Accessible.name: I18n.t("Şarkı konumu")
      }
    }
  }

  // ================================================================ text and controls
  Item {
    id: side
    anchors.left: deck.right
    anchors.leftMargin: 18
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom

    // ---- title: tall letters, scrolling when they do not fit
    Item {
      id: titleBox
      Reveal { id: rvTitle; trigger: page.shown; delay: 90; dy: 20 }
      transform: rvTitle.move
      y: 6
      width: parent.width
      height: titleText.implicitHeight
      clip: true
      readonly property bool overflow: titleText.implicitWidth > width
      Text {
        id: titleText
        text: music.title || I18n.t("Bir şey çalmıyor")
        textFormat: Text.PlainText
        font.family: Theme.clockFont
        font.pixelSize: 44
        font.weight: Font.Medium
        font.variableAxes: ({ "wght": 520 })
        color: Theme.fg
        x: 0
        SequentialAnimation on x {
          running: titleBox.overflow && page.shown && !Theme.reduceMotion
          loops: Animation.Infinite
          onRunningChanged: if (!running) titleText.x = 0
          PauseAnimation { duration: 1800 }
          NumberAnimation { to: titleBox.width - titleText.implicitWidth; duration: Math.max(1500, (titleText.implicitWidth - titleBox.width) * 28); easing.type: Easing.InOutSine }
          PauseAnimation { duration: 1400 }
          NumberAnimation { to: 0; duration: 700; easing.type: Easing.InOutCubic }
        }
      }
    }
    // The line under the title: who is playing, and where. With several
    // players it is a text button: it opens the list to pick one (scroll
    // or right-click goes straight to the next).
    Row {
      id: byline
      Reveal { id: rvBy; trigger: page.shown; delay: 150; dy: 14 }
      transform: rvBy.move
      anchors.top: titleBox.bottom
      anchors.topMargin: -2
      width: parent.width
      spacing: 8
      readonly property bool pickable: music.choices.length > 1
      Equalizer {
        anchors.verticalCenter: parent.verticalCenter
        playing: music.playing
        color: music.accent
        barWidth: 2
        bars: 4
        maxHeight: 12
      }
      Text {
        id: sourceText
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width - 22 - (pickChevron.visible ? 18 : 0))
        elide: Text.ElideRight
        text: (music.artist || music.identity) + (music.album ? "  ·  " + music.album : "")
          + (byline.pickable && music.artist ? "  ·  " + music.nameOf(music.player) : "")
        textFormat: Text.PlainText
        font.pixelSize: 13
        font.underline: byline.pickable && sourceMouse.containsMouse
        color: byline.pickable && (sourceMouse.containsMouse || page.pickerOpen) ? Theme.fg : Theme.secondary
        Behavior on color { ColorAnimation { duration: Theme.ms(120) } }
      }
      Icon {
        id: pickChevron
        anchors.verticalCenter: parent.verticalCenter
        visible: byline.pickable
        name: "chevron-up"
        size: 12
        rotation: page.pickerOpen ? 0 : 180
        color: sourceText.color
        Behavior on rotation { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
      }
    }
    MouseArea {
      id: sourceMouse
      x: byline.x + sourceText.x - 4
      y: byline.y - 3
      width: sourceText.width + (pickChevron.visible ? pickChevron.width + 12 : 0) + 8
      height: byline.height + 6
      z: 11
      enabled: byline.pickable
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: event => event.button === Qt.RightButton ? music.cycle() : (page.pickerOpen = !page.pickerOpen)
      onWheel: wheel => music.cycle()
      Accessible.role: Accessible.ComboBox
      Accessible.name: I18n.t("Oynatıcı: %1").arg(music.nameOf(music.player))
      Accessible.description: I18n.t("%1 oynatıcı var. Tıkla: listeyi aç. Sağ tık: sıradaki.").arg(music.choices.length)
      Accessible.onPressAction: page.pickerOpen = !page.pickerOpen
    }

    // ---- time and progress
    Item {
      id: timeRow
      Reveal { id: rvTime; trigger: page.shown; delay: 200; dy: 12 }
      transform: rvTime.move
      anchors.top: byline.bottom
      anchors.topMargin: 12
      width: parent.width
      height: 30
      visible: music.available
      Text {
        id: elapsedText
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        text: music.length > 0 ? island.timer.format(page.fraction * music.length * 1000, false) : I18n.t("Canlı")
        textFormat: Text.PlainText
        font.family: Theme.raceFont
        font.pixelSize: 24
        color: Theme.fg
      }
      Text {
        anchors.left: elapsedText.right
        anchors.leftMargin: 6
        anchors.baseline: elapsedText.baseline
        visible: music.length > 0
        text: "/ " + island.timer.format(music.length * 1000, false)
        textFormat: Text.PlainText
        font.family: Theme.raceFont
        font.pixelSize: 14
        color: Theme.secondary
      }
    }
    Item {
      id: bar
      Reveal { id: rvBar; trigger: page.shown; delay: 240; dy: 0; dx: -20 }
      transform: rvBar.move
      anchors.top: timeRow.bottom
      anchors.topMargin: 6
      width: parent.width
      height: 14
      visible: music.length > 0
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: barMouse.containsMouse || page.scrubDragging ? 6 : 4
        radius: height / 2
        color: Theme.ink(Theme.light ? 0.12 : 0.16)
        Behavior on height { NumberAnimation { duration: Theme.ms(140) } }
        Rectangle {
          width: Math.max(parent.height, parent.width * page.fraction)
          height: parent.height
          radius: height / 2
          color: music.accent
        }
      }
      Rectangle {
        x: parent.width * page.fraction - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: barMouse.containsMouse || page.scrubDragging ? 12 : 0
        height: width; radius: width / 2
        color: Theme.fg
        Behavior on width { NumberAnimation { duration: Theme.ms(140); easing.type: Easing.OutBack } }
      }
      MouseArea {
        id: barMouse
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        enabled: music.canSeek
        cursorShape: music.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
        preventStealing: true
        function fractionAt(x) { return Math.max(0, Math.min(1, (x - 6) / bar.width)) }
        onPressed: mouse => { page.scrubFraction = fractionAt(mouse.x); page.scrubDragging = true }
        onPositionChanged: mouse => { if (page.scrubDragging) page.scrubFraction = fractionAt(mouse.x) }
        onReleased: { page.seekTo(page.scrubFraction); page.scrubDragging = false }
        onCanceled: page.scrubDragging = false
      }
      Accessible.role: Accessible.Slider
      Accessible.name: I18n.t("Şarkı konumu")
      activeFocusOnTab: music.canSeek
      Keys.onLeftPressed: music.seek(music.position - 5)
      Keys.onRightPressed: music.seek(music.position + 5)
    }
  }

  // ---- transport
  Row {
    id: transport
    Reveal { id: rvTransport; trigger: page.shown; delay: 290; dy: 10; fromScale: 0.6 }
    transform: rvTransport.move
    anchors.left: side.left
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 2
    spacing: 10

    IslandButton {
      size: 40; iconSize: 20
      icon: "prev"
      filled: false
      enabled2: music.available && (music.canPrevious || music.canSeek)
      accessibleName: I18n.t("Önceki parça")
      onClicked: { record.scratch -= 10; music.previous() }
    }
    IslandButton {
      size: 48; iconSize: 24
      icon: music.playing ? "pause" : "play"
      prominent: true
      tint: Theme.fg
      enabled2: music.available
      accessibleName: music.playing ? I18n.t("Duraklat") : I18n.t("Oynat")
      hint: I18n.t("Boşluk")
      onClicked: music.togglePlaying()
    }
    IslandButton {
      size: 40; iconSize: 20
      icon: "next"
      filled: false
      enabled2: music.canNext
      accessibleName: I18n.t("Sonraki parça")
      onClicked: { record.scratch += 10; music.next() }
    }
  }

  // ---- player list
  property bool pickerOpen: false
  onShownChanged: if (!shown) pickerOpen = false
  readonly property bool pickable: music.choices.length > 1
  onPickableChanged: if (!pickable) pickerOpen = false

  // Click anywhere else on the page closes the list.
  MouseArea {
    anchors.fill: parent
    visible: page.pickerOpen
    z: 9
    onClicked: page.pickerOpen = false
  }

  Popover {
    id: picker
    z: 10
    open: page.pickerOpen && page.pickable
    width: 300
    arrowTop: true
    title: I18n.t("Oynatıcı seç")
    // Re-read when the list opens or the line changes (mapToItem alone is not
    // a binding dependency).
    readonly property point at: { page.pickerOpen; sourceText.width; byline.y; side.x; page.width; return sourceText.mapToItem(page, 0, sourceText.height) }
    x: Math.max(0, Math.min(page.width - width, at.x - 16))
    y: at.y + 8
    arrowX: at.x + Math.min(sourceText.width, 60) / 2 - x

    // "Automatic" in the title row: back to following what plays.
    Text {
      parent: picker
      anchors.right: parent.right
      anchors.rightMargin: 16
      y: 12
      visible: music.pinned
      text: I18n.t("Otomatik")
      textFormat: Text.PlainText
      font.pixelSize: 12
      color: autoMouse.containsMouse ? Theme.fg : Theme.blue
      MouseArea {
        id: autoMouse
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { music.unpin(); page.pickerOpen = false }
        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Otomatik: çalanı göster")
      }
    }

    Column {
      width: parent.width
      spacing: 2
      Repeater {
        model: music.choices
        delegate: Rectangle {
          id: option
          required property var modelData
          readonly property bool current: modelData === music.player
          width: parent.width
          height: 44
          radius: 12
          color: optMouse.pressed ? Theme.fillPressed : optMouse.containsMouse ? Theme.fillHover : current ? Theme.fill : "transparent"
          Behavior on color { ColorAnimation { duration: Theme.ms(110) } }

          Icon {
            id: optIcon
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            source: music.iconOf(option.modelData)
            name: source ? "" : "music"
            size: 22
            color: Theme.secondary
          }
          Column {
            anchors.left: optIcon.right
            anchors.leftMargin: 12
            anchors.right: optState.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Label {
              width: parent.width
              text: music.nameOf(option.modelData)
              font.pixelSize: 13
              strong: option.current
            }
            Label {
              width: parent.width
              text: (option.modelData.trackTitle || "") + (option.modelData.trackArtist ? " — " + option.modelData.trackArtist : "")
              font.pixelSize: 11
              color: Theme.secondary
            }
          }
          Row {
            id: optState
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Equalizer {
              anchors.verticalCenter: parent.verticalCenter
              visible: option.modelData.isPlaying
              playing: true
              color: Theme.green
              barWidth: 2
              maxHeight: 12
            }
            Icon {
              anchors.verticalCenter: parent.verticalCenter
              name: "check"
              size: 15
              color: Theme.blue
              opacity: option.current ? 1 : 0
            }
          }
          MouseArea {
            id: optMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { music.select(option.modelData); page.pickerOpen = false }
          }
          Accessible.role: Accessible.RadioButton
          Accessible.name: music.nameOf(option.modelData) + ", " + (option.modelData.trackTitle || "") + (option.modelData.isPlaying ? I18n.t(", çalıyor") : "")
          Accessible.checked: option.current
        }
      }
    }
  }
}
