import QtQuick
import "../components"

// Countdown timer and stopwatch, as a kitchen timer.
//
// On the right a dial like a Time Timer: a slice from twelve o'clock shows
// the minutes left (one turn is an hour) and shrinks as they pass. Turn it
// (drag round it, or scroll over it) to set the time; the knob in the middle
// starts, pauses and resumes. On the left the time in tall thin figures that
// roll as they change, and under them presets or the running timer's
// buttons. When the time is up the dial rings like a bell and the figures
// flash. The stopwatch's slice is green and fills once a minute.
Page {
  id: page

  property var island
  readonly property var timer: island.timer
  property int pickMinutes: 5
  property double lastDurationMs: 300000

  implicitHeight: 196

  function tinted(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

  readonly property bool running: timer.active
  readonly property bool stopwatch: timer.mode === "stopwatch"
  readonly property color tone: timer.ringing ? Theme.red : stopwatch ? Theme.green : Theme.orange
  // Minutes the dial shows (one turn is an hour).
  readonly property real dialMinutes: !running ? pickMinutes
    : stopwatch ? (timer.elapsedMs % 60000) / 1000
    : timer.remainingMs / 60000
  readonly property string readout: !running ? timer.format(pickMinutes * 60000, false)
    : timer.ringing ? "0:00" : timer.display

  Connections {
    target: page.timer
    function onDurationMsChanged() { if (page.timer.durationMs > 0) page.lastDurationMs = page.timer.durationMs }
  }

  // A figure that rolls: the old one slides up and out, the new one in from
  // below.
  component RollChar: Item {
    id: rc
    property string ch: "0"
    property real size: 100
    property color color: Theme.fg
    readonly property bool narrow: ch === ":" || ch === "." || ch === ","
    // Measured with a hidden Text so the size follows the font once it has
    // loaded (FontMetrics' functions are not re-evaluated when it does).
    width: Math.ceil(measure.implicitWidth)
    height: Math.ceil(measure.implicitHeight)
    clip: true
    property string prev: ch
    property real t: 1
    property int order: 0
    // Opening the page, each figure rolls in from below, one after another.
    Connections {
      target: page
      function onShownChanged() { if (page.shown && !Theme.reduceMotion) { rc.t = 0; rc.prev = ""; enter.restart() } }
    }
    Timer { id: enter; interval: 60 + rc.order * 70; onTriggered: roll.restart() }
    onChChanged: {
      if (Theme.reduceMotion || !page.shown) { roll.stop(); prev = ch; t = 1; return }
      roll.restart()
    }
    NumberAnimation {
      id: roll
      target: rc; property: "t"; from: 0; to: 1
      duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.2
      onFinished: rc.prev = rc.ch
    }
    Text {
      id: measure
      visible: false
      text: rc.narrow ? rc.ch : "0"
      textFormat: Text.PlainText
      font.family: Theme.clockFont
      font.pixelSize: rc.size
      font.variableAxes: ({ "wght": 260 })
    }
    Text {
      y: -rc.t * rc.height
      visible: rc.t < 1
      text: rc.prev
      textFormat: Text.PlainText
      font.family: Theme.clockFont
      font.pixelSize: rc.size
      font.variableAxes: ({ "wght": 260 })
      color: rc.color
      opacity: 1 - rc.t
    }
    Text {
      y: (1 - rc.t) * rc.height
      text: rc.ch
      textFormat: Text.PlainText
      font.family: Theme.clockFont
      font.pixelSize: rc.size
      font.variableAxes: ({ "wght": 260 })
      color: rc.color
    }
  }

  // ================================================================ figures
  Item {
    id: left
    anchors.left: parent.left
    anchors.right: dial.left
    anchors.rightMargin: 14
    anchors.top: parent.top
    anchors.bottom: parent.bottom

    Text {
      id: caption
      Reveal { id: rvCaption; trigger: page.shown; dx: -18; dy: 0 }
      transform: rvCaption.move
      y: 4
      text: timer.ringing ? I18n.t("Süre doldu")
        : page.stopwatch ? I18n.t("Kronometre")
        : page.running ? (timer.paused ? I18n.t("Duraklatıldı") : (timer.label || I18n.t("Zamanlayıcı")))
        : I18n.t("Kaç dakika?")
      textFormat: Text.PlainText
      font.family: Theme.raceFont
      font.pixelSize: 16
      color: page.running ? page.tone : Theme.secondary
    }

    Row {
      id: figures
      anchors.top: caption.bottom
      anchors.topMargin: -10
      readonly property real size: Math.min(124, left.width / Math.max(3.2, page.readout.length * 0.42))
      Repeater {
        model: page.readout.length
        delegate: RollChar {
          required property int index
          ch: page.readout.charAt(index)
          order: index
          size: figures.size
          color: timer.ringing ? (flash.on ? Theme.red : Theme.fg)
            : page.running && !timer.paused ? page.tone : Theme.fg
          Behavior on color { ColorAnimation { duration: Theme.ms(160) } }
        }
      }
      Accessible.role: Accessible.StaticText
      Accessible.name: (page.stopwatch ? I18n.t("Geçen süre %1") : I18n.t("Kalan süre %1")).arg(page.readout)
      SequentialAnimation on x {
        running: timer.ringing && !Theme.reduceMotion
        loops: Animation.Infinite
        onRunningChanged: if (!running) figures.x = 0
        NumberAnimation { to: -5; duration: 50 }
        NumberAnimation { to: 5; duration: 90 }
        NumberAnimation { to: -3; duration: 80 }
        NumberAnimation { to: 0; duration: 60 }
        PauseAnimation { duration: 600 }
      }
      // Paused, the figures breathe.
      SequentialAnimation on opacity {
        running: timer.paused && !timer.ringing && !Theme.reduceMotion && page.shown
        loops: Animation.Infinite
        onRunningChanged: if (!running) figures.opacity = 1
        NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
      }
    }
    Timer {
      id: flash
      property bool on: true
      interval: 420; repeat: true
      running: timer.ringing
      onTriggered: on = !on
      onRunningChanged: on = true
    }

    // ---- under the figures: presets, or the running timer's buttons
    Row {
      id: presets
      visible: !page.running
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 4
      spacing: 6
      Repeater {
        model: [5, 10, 25, 45]
        delegate: Rectangle {
          id: chip
          required property int modelData
          required property int index
          readonly property bool on: page.pickMinutes === modelData
          Reveal { id: rvChip; trigger: page.shown; delay: 240 + index * 55; dy: 10; fromScale: 0.5 }
          transform: rvChip.move
          width: Math.max(40, chipText.implicitWidth + 22); height: 32; radius: 16
          color: on ? page.tinted(Theme.orange, 0.2) : chipMouse.containsMouse ? Theme.fillHover : Theme.fill
          border.width: on ? 1.25 : 0
          border.color: Theme.orange
          scale: chipMouse.pressed ? 0.92 : 1
          Behavior on scale { NumberAnimation { duration: 90 } }
          Behavior on color { ColorAnimation { duration: Theme.ms(120) } }
          Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.modelData
            textFormat: Text.PlainText
            font.family: Theme.raceFont
            font.pixelSize: 16
            color: chip.on ? Theme.orange : Theme.fg
          }
          MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: page.pickMinutes = chip.modelData
          }
          Accessible.role: Accessible.Button
          Accessible.name: I18n.count(chip.modelData, "minute")
          Accessible.onPressAction: page.pickMinutes = chip.modelData
        }
      }
      Item { width: 4; height: 1 }
      IslandButton {
        size: 32
        icon: "timer"
        iconSize: 16
        tint: Theme.green
        fillColor: page.tinted(Theme.green, 0.16)
        accessibleName: I18n.t("Kronometre başlat")
        onClicked: timer.startStopwatch()
      }
    }
    Row {
      visible: page.running
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 4
      Reveal { id: rvRun; trigger: page.shown; delay: 240; dy: 12; fromScale: 0.7 }
      transform: rvRun.move
      spacing: 8
      IslandButton {
        visible: timer.mode === "countdown"
        size: 38
        text: "+1"
        fontSize: 14
        accessibleName: I18n.t("Bir dakika ekle")
        onClicked: {
          // After the ring the timer is paused at zero: +1 restarts it.
          var wasRinging = timer.ringing
          timer.addSeconds(60)
          if (wasRinging && timer.paused && timer.remainingMs > 0) timer.togglePause()
        }
      }
      IslandButton {
        visible: timer.ringing
        size: 38
        icon: "restart"
        iconSize: 18
        tint: Theme.orange
        fillColor: page.tinted(Theme.orange, 0.18)
        accessibleName: I18n.t("Tekrarla")
        onClicked: timer.startCountdown(page.lastDurationMs / 1000, timer.label)
      }
      IslandButton {
        size: 38
        icon: timer.ringing ? "check" : "x"
        iconSize: 18
        prominent: timer.ringing
        tint: Theme.fg
        accessibleName: timer.ringing ? I18n.t("Tamam") : I18n.t("İptal")
        hint: timer.ringing ? "Esc" : ""
        onClicked: { timer.ringing ? timer.dismissRing() : timer.cancel(); if (!timer.active) island.collapse() }
      }
    }
  }

  // ================================================================ dial
  Item {
    id: dial
    Reveal { id: rvDial; trigger: page.shown; fromScale: 0.75; fromRotation: -70; dy: 0; duration: 720 }
    transform: rvDial.move
    width: 188; height: 188
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter

    readonly property real r: width / 2
    // Ringing, the whole dial shakes like a bell.
    property real bell: 0
    rotation: bell
    SequentialAnimation {
      running: timer.ringing && !Theme.reduceMotion
      loops: Animation.Infinite
      onRunningChanged: if (!running) dial.bell = 0
      NumberAnimation { target: dial; property: "bell"; to: -9; duration: 45 }
      NumberAnimation { target: dial; property: "bell"; to: 9; duration: 90 }
      NumberAnimation { target: dial; property: "bell"; to: -7; duration: 85 }
      NumberAnimation { target: dial; property: "bell"; to: 6; duration: 80 }
      NumberAnimation { target: dial; property: "bell"; to: -3; duration: 70 }
      NumberAnimation { target: dial; property: "bell"; to: 0; duration: 60 }
      PauseAnimation { duration: 520 }
    }

    // The face.
    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: Theme.light ? "#f7f5f1" : "#141416"
      border.width: 1
      border.color: Theme.ink(Theme.light ? 0.14 : 0.18)
    }

    // The slice, from twelve o'clock clockwise. Set by hand it swings
    // there on a spring; running, it follows the time.
    readonly property real goal: page.dialMinutes >= 60 ? 60 : page.dialMinutes
    property real slice: goal
    Behavior on slice {
      enabled: !page.running && !Theme.reduceMotion
      SpringAnimation { spring: 4; damping: 0.45; epsilon: 0.02 }
    }
    // Opening the page, the slice sweeps up from nothing.
    property real intro: 1
    onSliceChanged: wedge.requestPaint()
    onIntroChanged: wedge.requestPaint()
    Connections {
      target: page
      function onShownChanged() {
        if (page.shown && !Theme.reduceMotion) { dial.intro = 0; introAnim.restart() }
      }
    }
    NumberAnimation { id: introAnim; target: dial; property: "intro"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }

    Canvas {
      id: wedge
      anchors.fill: parent
      anchors.margins: 15
      readonly property color col: page.tone
      onColChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d"), r = width / 2
        ctx.reset()
        var a = dial.slice * dial.intro / 60 * Math.PI * 2
        if (a <= 0.002) return
        ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.92)
        ctx.beginPath()
        ctx.moveTo(r, r)
        ctx.arc(r, r, r, -Math.PI / 2, -Math.PI / 2 + a, false)
        ctx.closePath()
        ctx.fill()
        // A lighter rim on the slice's edge.
        ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.25)
        ctx.lineWidth = 1.5
        ctx.beginPath()
        ctx.arc(r, r, r - 1, -Math.PI / 2, -Math.PI / 2 + a, false)
        ctx.stroke()
      }
    }

    // Ticks and the five-minute numbers.
    Canvas {
      anchors.fill: parent
      readonly property color ink: Theme.fg
      onInkChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d"), r = width / 2
        ctx.reset()
        ctx.lineCap = "round"
        for (var i = 0; i < 60; i++) {
          var a = i / 60 * Math.PI * 2 - Math.PI / 2, big = i % 5 === 0
          var r1 = r - 5, r2 = r - (big ? 13 : 9)
          ctx.strokeStyle = Qt.rgba(ink.r, ink.g, ink.b, big ? 0.8 : 0.3)
          ctx.lineWidth = big ? 2 : 1
          ctx.beginPath()
          ctx.moveTo(r + Math.cos(a) * r1, r + Math.sin(a) * r1)
          ctx.lineTo(r + Math.cos(a) * r2, r + Math.sin(a) * r2)
          ctx.stroke()
        }
      }
    }
    Repeater {
      model: 12
      delegate: Text {
        required property int index
        readonly property real a: index / 12 * Math.PI * 2 - Math.PI / 2
        x: dial.r + Math.cos(a) * (dial.r - 25) - width / 2
        y: dial.r + Math.sin(a) * (dial.r - 25) - height / 2
        text: index * 5
        textFormat: Text.PlainText
        font.family: Theme.raceFont
        font.pixelSize: 11
        color: Theme.ink(0.65)
      }
    }

    // The hand at the slice's end; its tip is the grip for turning.
    Item {
      anchors.centerIn: parent
      width: 1; height: 1
      rotation: dial.slice * dial.intro / 60 * 360
      Rectangle {
        x: -1.5; y: -(dial.r - 16)
        width: 3; height: dial.r - 16 - 30
        radius: 1.5
        color: Theme.fg
        opacity: 0.85
      }
      Rectangle {
        x: -6; y: -(dial.r - 12)
        width: 12; height: 12; radius: 6
        color: Theme.fg
        border.width: 2
        border.color: page.tone
        scale: dialMouse.pressed ? 1.5 : dialMouse.containsMouse && !page.running ? 1.2 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.005 } }
      }
    }

    // Turn the dial: drag round it, or scroll.
    MouseArea {
      id: dialMouse
      anchors.fill: parent
      enabled: !page.running
      hoverEnabled: true
      cursorShape: enabled ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
      preventStealing: true
      function minutesAt(mx, my) {
        var a = Math.atan2(mx - dial.r, -(my - dial.r)) * 180 / Math.PI
        if (a < 0) a += 360
        return Math.round(a / 6) || 60
      }
      onPressed: mouse => page.pickMinutes = Math.max(1, minutesAt(mouse.x, mouse.y))
      onPositionChanged: mouse => {
        if (!pressed) return
        var m = minutesAt(mouse.x, mouse.y)
        // Across twelve o'clock it stops at the ends instead of jumping.
        if (page.pickMinutes >= 45 && m <= 15) m = 60
        else if (page.pickMinutes <= 15 && m >= 45) m = 1
        page.pickMinutes = Math.max(1, Math.min(60, m))
      }
    }
    WheelHandler {
      enabled: !page.running
      onWheel: event => {
        var d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
        if (d === 0) return
        page.pickMinutes = Math.max(1, Math.min(60, page.pickMinutes + (d > 0 ? 1 : -1)))
      }
    }

    // The knob: start, pause, resume, done.
    Rectangle {
      id: knob
      anchors.centerIn: parent
      width: 58; height: 58; radius: 29
      readonly property bool ticking: page.running && !timer.paused && !timer.ringing
      color: ticking ? (Theme.light ? "#ffffff" : "#232327") : page.tone
      border.width: 1
      border.color: Theme.ink(0.2)
      scale: knobMouse.pressed ? 0.9 : knobMouse.containsMouse ? 1.07 : 1
      Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.005 } }
      Behavior on color { ColorAnimation { duration: Theme.ms(180) } }
      // Grip notches, turning with the slice.
      Repeater {
        model: 18
        delegate: Rectangle {
          required property int index
          readonly property real a: index / 18 * Math.PI * 2 + dial.slice / 60 * Math.PI * 2
          x: 29 + Math.cos(a) * 25 - 1; y: 29 + Math.sin(a) * 25 - 1
          width: 2; height: 2; radius: 1
          color: knob.ticking ? Theme.ink(0.3) : Qt.rgba(0, 0, 0, 0.28)
        }
      }
      // Ticking, a ring pulses out of the knob each second.
      Rectangle {
        id: pulse
        anchors.centerIn: parent
        width: parent.width; height: width; radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: page.tone
        opacity: 0
        visible: knob.ticking
      }
      SequentialAnimation {
        running: knob.ticking && page.shown && !Theme.reduceMotion
        loops: Animation.Infinite
        ParallelAnimation {
          NumberAnimation { target: pulse; property: "width"; from: 58; to: 92; duration: 900; easing.type: Easing.OutCubic }
          NumberAnimation { target: pulse; property: "opacity"; from: 0.55; to: 0; duration: 900; easing.type: Easing.OutCubic }
        }
        PauseAnimation { duration: 100 }
      }
      Icon {
        anchors.centerIn: parent
        name: timer.ringing ? "check" : knob.ticking ? "pause" : "play"
        size: 24
        color: knob.ticking ? page.tone : "#ffffff"
      }
      MouseArea {
        id: knobMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          if (timer.ringing) { timer.dismissRing(); island.collapse() }
          else if (!page.running) timer.startCountdown(page.pickMinutes * 60)
          else timer.togglePause()
        }
      }
      Accessible.role: Accessible.Button
      Accessible.name: timer.ringing ? I18n.t("Tamam")
        : !page.running ? I18n.t("Zamanlayıcıyı başlat")
        : timer.paused ? I18n.t("Devam et") : I18n.t("Duraklat")
    }

    // Past an hour, the whole hours beside the knob.
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: knob.bottom
      anchors.topMargin: 3
      readonly property int hours: page.stopwatch ? Math.floor(timer.elapsedMs / 3600000) : Math.floor(page.dialMinutes / 60)
      visible: page.running && hours > 0
      text: "+" + hours + "h"
      textFormat: Text.PlainText
      font.family: Theme.raceFont
      font.pixelSize: 11
      color: page.tone
    }
  }
}
