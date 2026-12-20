import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"

// One per screen (Island.qml makes them with Variants).
//
// On every screen but the island's own, a small island: the time, what is
// playing, a running timer or a screen recording, and for a moment the
// island's notifications and what was just copied. It never takes input:
// moving the pointer onto its screen brings the island itself there, and
// the mini island moves over to the screen just left.
//
// Start-up, the "drop": once the island has landed, a drop of glass buds off
// its end (Island.qml, in the island's own glass), pinches off and leaves.
// The island's screen carries it on, speeding up, over the edge (this file,
// `outgoing`); the next screen takes it in at the edge facing back, braking
// toward the middle (`incoming`), where the glass reaches out to catch it,
// swallows it and springs open into the mini island with a flash of light
// and a ripple. Head, tail and the streak between them are one liquid
// (components/LiquidGlass.qml), so the drop stretches with speed and rounds
// up as it slows.
Scope {
  id: mini

  required property var modelData      // ShellScreen
  required property var host

  readonly property var scr: modelData
  readonly property bool isMain: !!scr && host.screenName === scr.name
  readonly property bool multi: Quickshell.screens.length > 1
  // Which way this screen lies from the island's ("left", "right", "up",
  // "down"): the way a drop travels to get here.
  readonly property string entryDir: host.dirTo(host.screenObj, scr)
  readonly property bool entryVertical: entryDir === "up" || entryDir === "down"
  // Screens between this one and the island's in the same direction wait a
  // little longer, so the drops land one after another.
  readonly property int order: {
    var m = host.screenObj
    if (!m || !scr) return 0
    var all = Quickshell.screens, n = 0
    function far(o) { return Math.abs(o.x - m.x) + Math.abs(o.y - m.y) }
    for (var i = 0; i < all.length; i++) {
      if (all[i].name === scr.name || all[i].name === m.name) continue
      if (host.dirTo(m, all[i]) === entryDir && far(all[i]) < far(scr)) n++
    }
    return n
  }

  // A fullscreen window on this screen: out of the way (island's table).
  readonly property bool fullscreenHere: !!host.cfg("hideOnFullscreen") && !!scr && host.fullscreenOn[scr.name] === true

  readonly property bool wantOn: host.miniOn && !host.userHidden && multi && !isMain && host.minisLaunched
    && host.introDone && !host.captureHidden && !fullscreenHere

  // ---------------------------------------------------------------- state
  // off → (flying →) growing → on → leaving → off
  property string phase: "off"
  property bool waitingForDrop: false      // start-up: a drop is on its way here
  property real pillW: 0
  property real pillH: 0
  property real headR: 0
  property real energy: 0
  property real ripple: 0

  readonly property int topY: host.topY
  readonly property int compactH: host.compactH
  readonly property real dropR: host.budR0

  onWantOnChanged: decide()
  Component.onCompleted: decide()
  function decide() {
    if (wantOn) {
      if (phase === "off" || phase === "leaving") {
        if (waitingForDrop) dropFallback.restart()
        else appear()
      }
    } else if (phase !== "off" && phase !== "leaving") {
      leave()
    }
  }

  Connections {
    target: mini.host
    function onLaunchMinis(fly) {
      if (!fly || !mini.multi) return
      if (mini.isMain) {
        mini.courierTall = mini.host.dirHasScreen("up") || mini.host.dirHasScreen("down")
        mini.armedOut = true
        return
      }
      // Played again (IPC): out of sight first, then the drop.
      growAnim.stop(); leaveAnim.stop(); inAnim.stop(); reachAnim.stop(); swallow.stop()
      inFlight.live = false
      mini.phase = "off"
      mini.pillW = 0
      mini.headR = 0
      mini.courierTall = mini.entryVertical
      mini.waitingForDrop = true
      dropFallback.restart()
    }
    function onBudLaunched(dir) { if (mini.isMain) mini.launchOut(dir) }
    function onDropCrossed(dir, speed) {
      if (!mini.waitingForDrop || mini.isMain || dir !== mini.entryDir) return
      mini.waitingForDrop = false
      dropFallback.stop()
      // Not wanted here now (a fullscreen window): no landing.
      if (!mini.wantOn) return
      incomingDelay.speed = speed
      incomingDelay.interval = 50 + mini.order * 150
      incomingDelay.restart()
    }
  }
  // A drop that never comes (the island's screen changed mid-flight): just
  // appear.
  Timer {
    id: dropFallback
    interval: 2600
    onTriggered: { mini.waitingForDrop = false; mini.decide() }
  }
  Timer {
    id: incomingDelay
    property real speed: 3
    onTriggered: mini.launchIn(speed)
  }

  // ---------------------------------------------------------------- flights
  // A drop's trip across one screen, as a 0..1 progress `p` (run linearly),
  // along the unit direction (ux, uy) from a start (ox, oy) measured from
  // the screen's middle across and the island's middle down.
  //   out: from the island, already moving (v0), speeding up, over the
  //        edge in `duration`
  //   in:  from beyond the edge, fast, braking to a stop at the island's
  //        place
  component Flight: QtObject {
    property bool live: false
    property real p: 0
    property int duration: 300
    property string kind: "out"
    property real ux: 1
    property real uy: 0
    property real ox: 0
    property real oy: 0
    property real dist: 0
    property real v0: 0
    readonly property real acc: kind === "out" ? 2 * (dist - v0 * duration) / (duration * duration) : 0
    readonly property real t: p * duration
    readonly property real s: kind === "out" ? v0 * t + acc * t * t / 2 : dist * (1 - Math.pow(1 - p, 3))
    readonly property real x: ox + ux * s
    readonly property real y: oy + uy * s
    readonly property real speed: kind === "out" ? v0 + acc * t : 3 * dist / duration * Math.pow(1 - p, 2)
    readonly property real vEnd: kind === "out" ? v0 + acc * duration : 0
  }

  // The island's screen: one drop out toward each direction with a screen.
  property bool armedOut: false
  property bool courierTall: false        // a drop goes up or down: the courier spans the screen
  Flight { id: outRight; kind: "out"; ux: 1 }
  Flight { id: outLeft; kind: "out"; ux: -1 }
  Flight { id: outDown; kind: "out"; ux: 0; uy: 1 }
  Flight { id: outUp; kind: "out"; ux: 0; uy: -1 }
  readonly property var outFlights: [outRight, outLeft, outDown, outUp]
  function launchOut(dir) {
    var i = ["right", "left", "down", "up"].indexOf(dir)
    if (i < 0) return
    var f = outFlights[i], a = [outRightAnim, outLeftAnim, outDownAnim, outUpAnim][i]
    var W = scr ? scr.width : 1600, H = scr ? scr.height : 900, r = dropR, d = host.budDist(1)
    var start
    if (dir === "right" || dir === "left") {
      start = host.budEnd(dir === "right" ? 1 : -1) + d
      f.ox = f.ux * start; f.oy = 0
      f.dist = Math.max(20, W / 2 + r * 3 - start)
    } else {
      start = compactH / 2 + d
      f.ox = 0; f.oy = f.uy * start
      f.dist = Math.max(20, dir === "down" ? H - draw.cy - start + r * 3 : draw.cy + r * 3 - start)
    }
    f.v0 = host.budExitV
    // Long trips (across, or falling down the screen) speed up; a drop
    // already at the top edge just goes on out.
    f.duration = f.dist > 200 ? Math.round(Math.min(460, 180 + f.dist * 0.16)) : Math.max(50, Math.round(f.dist / f.v0 * 0.8))
    f.p = 0
    f.live = true
    a.restart()
  }
  function crossed(f, dir) { f.live = false; host.dropCrossed(dir, f.vEnd); disarm() }
  SequentialAnimation {
    id: outRightAnim
    NumberAnimation { target: outRight; property: "p"; from: 0; to: 1; duration: outRight.duration }
    ScriptAction { script: mini.crossed(outRight, "right") }
  }
  SequentialAnimation {
    id: outLeftAnim
    NumberAnimation { target: outLeft; property: "p"; from: 0; to: 1; duration: outLeft.duration }
    ScriptAction { script: mini.crossed(outLeft, "left") }
  }
  SequentialAnimation {
    id: outDownAnim
    NumberAnimation { target: outDown; property: "p"; from: 0; to: 1; duration: outDown.duration }
    ScriptAction { script: mini.crossed(outDown, "down") }
  }
  SequentialAnimation {
    id: outUpAnim
    NumberAnimation { target: outUp; property: "p"; from: 0; to: 1; duration: outUp.duration }
    ScriptAction { script: mini.crossed(outUp, "up") }
  }
  function disarm() { if (!outRight.live && !outLeft.live && !outDown.live && !outUp.live) armedOut = false }

  // Any other screen: the drop coming in, from the edge facing the
  // island's screen: across from the side, down from the top (a short
  // drop straight into place), or up from the bottom (rising the whole
  // height of the screen).
  Flight { id: inFlight; kind: "in" }
  function launchIn(speed) {
    var W = scr ? scr.width : 1600, H = scr ? scr.height : 900, r = dropR, reach
    inFlight.ux = entryDir === "right" ? 1 : entryDir === "left" ? -1 : 0
    inFlight.uy = entryDir === "down" ? 1 : entryDir === "up" ? -1 : 0
    if (!entryVertical) reach = W / 2 + r * 3
    else if (entryDir === "down") reach = draw.cy + r * 3
    else reach = H - draw.cy + r * 3
    inFlight.ox = -inFlight.ux * reach
    inFlight.oy = -inFlight.uy * reach
    inFlight.dist = reach
    // Comes in at the speed it left the other screen, then brakes.
    inFlight.duration = Math.max(reach < 200 ? 260 : 520, Math.min(900, 3 * reach / Math.max(0.5, speed)))
    catchAt = reach < 200 ? 0.3 : 0.74
    leaveAnim.stop(); growAnim.stop()
    inFlight.p = 0
    inFlight.live = true
    headR = dropR
    pillW = 0
    pillH = compactH
    phase = "flying"
    caught = false
    inAnim.restart()
  }
  property real catchAt: 0.74
  property bool caught: false
  SequentialAnimation {
    id: inAnim
    NumberAnimation { target: inFlight; property: "p"; from: 0; to: 1; duration: inFlight.duration }
    ScriptAction { script: mini.land() }
  }
  // Near the middle the glass reaches out for the drop (it is drawn toward
  // it through the liquid join).
  Connections {
    target: inFlight
    function onPChanged() {
      if (!mini.caught && inFlight.live && inFlight.p > mini.catchAt) {
        mini.caught = true
        reachAnim.restart()
      }
    }
  }
  NumberAnimation {
    id: reachAnim
    target: mini; property: "pillW"; from: 0; to: mini.compactH * 0.92
    duration: 220; easing.type: Easing.OutCubic
  }
  function land() {
    inFlight.live = false
    reachAnim.stop()
    swallow.restart()
    phase = "on"
    flashAnim.restart()
    rippleAnim.restart()
  }
  NumberAnimation { id: swallow; target: mini; property: "headR"; to: 0; duration: 200; easing.type: Easing.InCubic }

  // ---------------------------------------------------------------- appear / leave
  // Without a drop (the island moved to another screen, a screen was
  // plugged in, reduced motion): grows out of a point and springs open.
  function appear() {
    leaveAnim.stop()
    if (Theme.reduceMotion) { pillW = targetW; pillH = targetH; phase = "on"; return }
    headR = 0
    pillH = compactH
    phase = "growing"
    growAnim.restart()
  }
  SequentialAnimation {
    id: growAnim
    NumberAnimation { target: mini; property: "pillW"; from: 0; to: mini.compactH; duration: 170; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
    ScriptAction { script: { mini.phase = "on"; flashAnim.restart() } }
  }
  function leave() {
    growAnim.stop(); inAnim.stop(); reachAnim.stop()
    inFlight.live = false
    phase = "leaving"
    leaveAnim.restart()
  }
  SequentialAnimation {
    id: leaveAnim
    NumberAnimation { target: mini; property: "pillW"; to: 0; duration: Theme.reduceMotion ? 0 : 200; easing.type: Easing.InCubic }
    ScriptAction { script: { mini.phase = "off"; mini.decide() } }
  }

  SequentialAnimation {
    id: flashAnim
    NumberAnimation { target: mini; property: "energy"; to: 0.9; duration: 90; easing.type: Easing.OutQuad }
    NumberAnimation { target: mini; property: "energy"; to: 0; duration: 650; easing.type: Easing.InOutQuad }
  }
  NumberAnimation {
    id: rippleAnim
    target: mini; property: "ripple"; from: 0; to: 1
    duration: 760; easing.type: Easing.OutCubic
  }

  // ---------------------------------------------------------------- content
  readonly property var music: host.music
  readonly property var timer: host.timer
  readonly property bool recording: host.recording.active
  readonly property bool musicOn: music.available && music.playing
  readonly property bool timerOn: timer.active

  readonly property bool twelve: /h/.test(String(host.cfg("clockFormat"))) && !/H/.test(String(host.cfg("clockFormat")))
  readonly property string clock: Qt.locale(host.localeName).toString(new Date(host.nowMs), twelve ? "h:mm" : "HH:mm")

  // A notification: the island's own (mirrored while it shows it), else a copy.
  property var copyNote: null
  Timer { id: copyNoteTimer; interval: 1900; onTriggered: mini.copyNote = null }
  Connections {
    target: mini.host
    function onCopied(kind, count) {
      if (mini.isMain) return
      var sub = kind === "image" ? I18n.t("Görsel")
        : kind === "files" ? count + " " + I18n.t("dosya")
        : kind === "secret" ? I18n.t("Gizli içerik")
        : count + " " + I18n.t("karakter")
      mini.copyNote = { icon: "copy", title: I18n.t("Kopyalandı"), subtitle: sub, tint: Theme.blue }
      copyNoteTimer.restart()
    }
  }
  readonly property var note: host.mode === "peek" && host.peekData ? host.peekData : copyNote
  readonly property bool noting: note !== null && note !== undefined

  readonly property int lead: Math.round(compactH * 0.62)
  readonly property int edge: Math.round((compactH - lead) / 2) + 2
  readonly property bool hasLead: recording || musicOn || timerOn
  readonly property bool hasTrail: timerOn || musicOn
  readonly property real idleW: (hasLead ? edge + lead + 10 : 18) + clockText.implicitWidth
    + (hasTrail ? 10 + trailItem.implicitWidth + edge + 2 : 18)
  readonly property real noteH: Math.max(compactH + 14, 46)
  readonly property real noteW: Math.max(200, Math.min(380, noteH + 12 + Math.max(noteTitle.implicitWidth, noteSub.implicitWidth) + 22))
  readonly property real targetW: noting ? noteW : idleW
  readonly property real targetH: noting ? noteH : compactH

  // Open: follows the content on a spring (and springs open after landing).
  Binding { target: mini; property: "pillW"; value: mini.targetW; when: mini.phase === "on" }
  Binding { target: mini; property: "pillH"; value: mini.targetH; when: mini.phase === "on" }
  Behavior on pillW {
    enabled: mini.phase === "on" && !Theme.reduceMotion
    SpringAnimation { spring: 3.2; damping: 0.36; epsilon: 0.25 }
  }
  Behavior on pillH {
    enabled: mini.phase === "on" && !Theme.reduceMotion
    SpringAnimation { spring: 3.6; damping: 0.42; epsilon: 0.25 }
  }

  // ---------------------------------------------------------------- windows
  // Two layers, so neither ever changes size (a layer resized under moving
  // glass can drop a frame): `courier`, as wide as the screen, carries the
  // drops while they cross and is gone otherwise; `win` holds the mini
  // island. A drop coming in is handed from one to the other well inside
  // `win`, so it lands in the same liquid as the island that catches it.

  // Shared drawing helpers: a flight's head, tail and the streak between
  // them, in a window whose middle is the screen's; the tail trails further
  // the faster the drop goes.
  QtObject {
    id: draw
    readonly property real cy: mini.topY + mini.compactH / 2
    readonly property real r: mini.dropR
    readonly property color tint: mini.host.compactTint
    readonly property real rim: mini.host.hyprGlassOn ? 0 : mini.host.glassOn ? 1 : 0.35
    readonly property bool dark: Theme.light && !mini.host.hyprGlassOn
    readonly property var none: Qt.vector4d(0, 0, 0, 0)
    // Where a drop coming in passes from the courier to the island's layer.
    readonly property real handoff: win.width / 2 - 70
    function lag(f) { return f.live ? Math.min(r * 2.8, f.speed * 15) : 0 }
    function head(cx, f, rad) { return rad > 0.5 ? Qt.vector4d(cx + f.x, cy + f.y, rad, 0) : none }
    function tail(cx, f, rad) {
      var l = lag(f)
      return l > 2 && rad > 0.5 ? Qt.vector4d(cx + f.x - f.ux * l, cy + f.y - f.uy * l, rad * 0.62, 0) : none
    }
    function streak(cx, f, rad) {
      var l = lag(f)
      if (l <= 2 || rad <= 0.5) return none
      var hx = cx + f.x, hy = cy + f.y, tx = hx - f.ux * l, ty = hy - f.uy * l, h = rad * 1.05
      return f.uy === 0 ? Qt.vector4d(Math.min(hx, tx), hy - h / 2, Math.abs(hx - tx), h)
                        : Qt.vector4d(hx - h / 2, Math.min(hy, ty), h, Math.abs(hy - ty))
    }
    function round(v) { var c = Math.min(v.z, v.w) / 2; return Qt.vector4d(c, c, c, c) }
  }
  // Inside the island's layer (with room for the drop): drawn there.
  readonly property bool inNear: Math.abs(inFlight.x) <= draw.handoff && draw.cy + inFlight.y <= win.height - dropR - 8

  PanelWindow {
    id: courier
    screen: mini.scr
    readonly property bool busy: mini.armedOut || outRight.live || outLeft.live || outDown.live || outUp.live
      || mini.waitingForDrop || mini.phase === "flying"
    visible: !mini.host.captureHidden && busy
    anchors { top: true }
    implicitWidth: mini.scr ? mini.scr.width : 1920
    implicitHeight: mini.courierTall && mini.scr ? mini.scr.height : Math.max(mini.topY, 0) + mini.compactH + 24
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "dynamic-island"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    // Drops going out (the island's screen) and coming in (until handed on).
    Repeater {
      model: [outRight, outLeft, outDown, outUp, inFlight]
      delegate: LiquidGlass {
        required property var modelData
        readonly property bool incoming: modelData === inFlight
        readonly property real rad: !modelData.live ? 0 : incoming ? (mini.inNear ? 0 : mini.headR) : draw.r
        anchors.fill: parent
        visible: rad > 0.5
        rectB: draw.streak(courier.width / 2, modelData, rad)
        radB: draw.round(rectB)
        bub0: draw.head(courier.width / 2, modelData, rad)
        bub1: draw.tail(courier.width / 2, modelData, rad)
        blend: 15
        tint: draw.tint
        rim: draw.rim
        dark: draw.dark
        light: Qt.point(-0.55, -0.83)
      }
    }
  }

  PanelWindow {
    id: win
    screen: mini.scr
    // Mapped a little early while a drop is on its way, so it is there
    // when the drop is handed over.
    visible: !mini.host.captureHidden && !mini.isMain && (mini.phase !== "off" || mini.waitingForDrop)
    anchors { top: true }
    implicitWidth: mini.scr ? Math.min(mini.scr.width, 720) : 720
    implicitHeight: Math.max(mini.topY, 0) + Math.max(mini.noteH, mini.compactH) + 48
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // Same namespace as the island: the same backdrop blur (and HyprGlass).
    WlrLayershell.namespace: "dynamic-island"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    readonly property real cx: width / 2
    readonly property real cy: draw.cy
    readonly property real shownH: Math.min(mini.pillH, mini.pillW)
    readonly property real pillX: cx - mini.pillW / 2
    readonly property real pillY: mini.topY + (mini.compactH - shownH) / 2 * (mini.phase === "on" ? 0 : 1)
    readonly property real inR: mini.inNear ? mini.headR : 0

    // The mini island, and the drop landing in it.
    LiquidGlass {
      id: glass
      anchors.fill: parent
      visible: !mini.isMain && (mini.phase !== "off")
      rectA: mini.pillW > 0.5 ? Qt.vector4d(win.pillX, win.pillY, mini.pillW, win.shownH) : Qt.vector4d(0, 0, 0, 0)
      radA: Qt.vector4d(win.shownH / 2, win.shownH / 2, win.shownH / 2, win.shownH / 2)
      rectB: draw.streak(win.cx, inFlight, win.inR)
      radB: draw.round(rectB)
      bub0: draw.head(win.cx, inFlight, win.inR)
      bub1: draw.tail(win.cx, inFlight, win.inR)
      blend: mini.phase === "on" ? 11 : 15
      tint: mini.noting && Theme.light && mini.host.glassOn && !mini.host.hyprGlassOn
        ? Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Math.min(0.95, draw.tint.a + 0.3)) : draw.tint
      rim: draw.rim
      energy: mini.energy
      dark: draw.dark
      light: Qt.point(-0.55, -0.83)
    }

    // The ripple of the landing.
    Rectangle {
      visible: mini.ripple > 0 && mini.ripple < 1
      anchors.horizontalCenter: parent.horizontalCenter
      y: win.cy - height / 2
      width: mini.targetW + mini.ripple * 70
      height: mini.compactH + mini.ripple * 34
      radius: height / 2
      color: "transparent"
      border.width: 1.5
      border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.3 * (1 - mini.ripple))
      antialiasing: true
    }

    // ---- what it shows
    Item {
      id: body
      x: win.pillX
      y: win.pillY
      width: mini.pillW
      height: win.shownH
      clip: true
      readonly property bool ready: mini.phase === "on" && mini.pillW > mini.compactH * 1.4
      opacity: ready ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Theme.ms(body.ready ? 260 : 90) } }

      // Idle: [art / timer / rec] time [waveform / countdown]
      Item {
        id: idle
        anchors.fill: parent
        opacity: mini.noting ? 0 : 1
        scale: mini.noting ? 0.9 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
        Behavior on scale { NumberAnimation { duration: Theme.ms(200); easing.type: Easing.OutCubic } }

        Item {
          id: leadItem
          visible: mini.hasLead
          x: mini.edge
          anchors.verticalCenter: parent.verticalCenter
          width: mini.lead; height: mini.lead
          Art {
            anchors.fill: parent
            visible: !mini.recording && mini.musicOn
            radius: 7
            source: mini.music.artUrl
          }
          Icon {
            anchors.centerIn: parent
            visible: !mini.recording && !mini.musicOn && mini.timerOn
            name: "timer"
            size: Math.round(mini.lead * 0.82)
            color: Theme.orange
          }
          Rectangle {
            id: recDot
            anchors.centerIn: parent
            visible: mini.recording
            width: Math.round(mini.lead * 0.5); height: width; radius: width / 2
            color: Theme.red
            SequentialAnimation on opacity {
              running: recDot.visible && !Theme.reduceMotion
              loops: Animation.Infinite
              NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
              NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
          }
        }

        Label {
          id: clockText
          x: mini.hasLead ? mini.edge + mini.lead + 10 : 18
          anchors.verticalCenter: parent.verticalCenter
          text: mini.clock
          strong: true
          tabular: true
          Accessible.name: I18n.t("Saat ") + text
        }

        Item {
          id: trailItem
          visible: mini.hasTrail
          implicitWidth: mini.timerOn ? timerText.implicitWidth : eq.implicitWidth
          width: implicitWidth
          height: parent.height
          x: clockText.x + clockText.implicitWidth + 10
          Label {
            id: timerText
            visible: mini.timerOn
            anchors.verticalCenter: parent.verticalCenter
            text: mini.timer.display
            strong: true
            tabular: true
            color: mini.timer.ringing ? Theme.red : Theme.orange
          }
          Equalizer {
            id: eq
            visible: !mini.timerOn && mini.musicOn
            anchors.verticalCenter: parent.verticalCenter
            playing: mini.music.playing
            color: mini.music.accent
            barWidth: 3
            maxHeight: Math.round(mini.lead * 0.6)
          }
        }
      }

      // A notification: icon, title, a line under it.
      Item {
        id: noteView
        anchors.fill: parent
        opacity: mini.noting ? 1 : 0
        scale: mini.noting ? 1 : 0.9
        Behavior on opacity { NumberAnimation { duration: Theme.ms(mini.noting ? 240 : 120) } }
        Behavior on scale { NumberAnimation { duration: Theme.ms(240); easing.type: Easing.OutCubic } }
        readonly property var n: mini.note || ({})
        property var last: ({})
        onNChanged: if (mini.noting) last = n

        Rectangle {
          id: noteBadge
          x: 7
          anchors.verticalCenter: parent.verticalCenter
          width: mini.noteH - 14; height: width; radius: width / 2
          readonly property color tone: noteView.last.tint || Theme.fg
          color: Qt.rgba(tone.r, tone.g, tone.b, 0.18)
          Icon {
            anchors.centerIn: parent
            name: noteView.last.icon || "bell"
            size: Math.round(parent.width * 0.52)
            color: noteBadge.tone
          }
        }
        Column {
          anchors.left: noteBadge.right
          anchors.leftMargin: 10
          anchors.right: parent.right
          anchors.rightMargin: 16
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1
          Label {
            id: noteTitle
            width: parent.width
            text: noteView.last.title || ""
            strong: true
            font.pixelSize: 13
            elide: Text.ElideRight
          }
          Label {
            id: noteSub
            width: parent.width
            visible: text !== ""
            text: noteView.last.subtitle || ""
            font.pixelSize: 11
            color: Theme.secondary
            elide: Text.ElideRight
          }
        }
      }
    }
  }
}
