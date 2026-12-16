import QtQuick
import QtQuick.Window
import "MascotData.js" as Data

// The Claude mascot, acting out what Claude Code is doing:
//   thinking  looks around, walks, leaps     tool  works out
//   flag      waves: Claude needs you        done  stomps and throws confetti
//   rest      stands still
// Drawn on one canvas, repainted only when the picture changes.
Canvas {
  id: mascot

  property string mood: "rest"
  property real unit: 0.2          // pixels per drawing unit; the body is 107 × 86
  property real roam: 0            // pixels it may wander to the right
  property real headroom: 12       // pixels above its head for leaps and props
  readonly property real padLeft: Math.ceil(30 * unit)
  readonly property real padRight: Math.ceil(36 * unit)

  width: padLeft + Math.ceil(107 * unit) + roam + padRight
  height: Math.ceil(86 * unit) + headroom

  // What is on stage. Quick tools come and go between thoughts, so thinking
  // and tool only swap once the new one has lasted a moment.
  property string act: mood
  property real clock: 0
  property var clocks: ({})
  property bool mirrored: false    // walks back on every second lap
  onMoodChanged: {
    if ((mood === "thinking" || mood === "tool") && (act === "thinking" || act === "tool")) settle.restart()
    else { settle.stop(); play(mood) }
  }
  Timer { id: settle; interval: 900; onTriggered: mascot.play(mascot.mood) }
  // Where he stands: the other acts happen wherever his walk left him.
  property real spot: 0
  function play(next) {
    if (next === act) return
    clocks[act] = clock
    if (act === "thinking") {
      var gx = Data.walkPose(clock).gx
      spot = mirrored ? 1 - gx : gx
    }
    // Walking and lifting pick up where they left off.
    clock = next === "thinking" || next === "tool" ? (clocks[next] || 0) : 0
    act = next
    refresh()
  }

  readonly property bool moving: visible && !Theme.reduceMotion && act !== "rest" && !(act === "done" && clock >= 3)
  FrameAnimation {
    running: mascot.moving
    onTriggered: {
      // A hidden or stalled shell must not skip ahead.
      var t = mascot.clock + Math.min(frameTime, 0.1)
      if (mascot.act === "thinking" && t >= Data.walkLength) {
        t -= Data.walkLength
        if (mascot.roam > 0) mascot.mirrored = !mascot.mirrored
      }
      mascot.clock = t
      mascot.refresh()
    }
  }

  property var frame: null
  property var pose: null
  property string drawn: ""
  function refresh() {
    var still = Theme.reduceMotion
    var f = null, p = null, key
    if (act === "tool") f = still ? Data.gym[15] : Data.gymFrame(clock)
    else if (act === "flag") f = still ? Data.flag[3] : Data.flagFrame(clock)
    else if (act === "done" && clock < 3 && !still) f = Data.confettiFrame(clock)
    else p = act === "thinking" && !still ? Data.walkPose(clock) : Data.rest
    key = f ? act + (act === "tool" ? Data.gym : act === "flag" ? Data.flag : Data.confetti).indexOf(f) : JSON.stringify(p)
    if (key === drawn) return
    drawn = key; frame = f; pose = p
    requestPaint()
  }
  Component.onCompleted: refresh()
  onVisibleChanged: if (visible) requestPaint()
  onRoamChanged: requestPaint()

  // body, eyes, black props, white, confetti ×3, headband, dumbbell bar.
  // The props are black in the original; on the black island they go light.
  readonly property var tints: Theme.light
    ? ["#DD775B", "#000000", "#1d1d1f", "#c9c9ce", "#7CA4D0", "#DD8361", "#C87392", "#1A4C81", "#5D5B56"]
    : ["#DD775B", "#000000", "#8e8e93", "#ffffff", "#7CA4D0", "#DD8361", "#C87392", "#4F93D8", "#6e6c68"]
  onTintsChanged: requestPaint()

  onPaint: {
    var c = getContext("2d")
    c.reset()
    c.clearRect(0, 0, width, height)
    if (frame) paintFrame(c, frame)
    else if (pose) paintPose(c, pose)
  }

  function paintFrame(c, f) {
    // Snap edges to device pixels: neighbours meet without seams.
    var d = Screen.devicePixelRatio || 1, u = unit
    function px(v) { return Math.round(v * d) / d }
    var top = height / u, left = padLeft + spot * roam
    // Too low for the whole pole: slide the flag down behind his hand.
    var sink = act === "flag" ? Math.max(0, 158 - top) : 0
    if (sink) { draw(true); draw(false) } else draw()
    function draw(flagOnly) { for (var i = 0; i < f.length; i += 5) {
      var k = f[i + 4], y = f[i + 1], cloth = k === 2 || k === 3
      if (flagOnly !== undefined && flagOnly !== cloth) continue
      if (cloth) y += sink
      // The burst flies higher than the island is tall: lower its arc to fit.
      if (act === "done" && k >= 4 && k <= 6) y *= Math.min(1, (top - 2) / 189)
      var x0 = px(left + f[i] * u), x1 = px(left + (f[i] + f[i + 2]) * u)
      var y0 = px(height + y * u), y1 = px(height + (y + f[i + 3]) * u)
      c.fillStyle = tints[k]
      c.fillRect(x0, y0, Math.max(1 / d, x1 - x0), Math.max(1 / d, y1 - y0))
    } }
  }

  function paintPose(c, p) {
    function rect(x, y, w, h, k) { c.fillStyle = mascot.tints[k]; c.fillRect(x, y, w, h) }
    function around(x, y, deg, sy) {
      c.translate(x, y); c.rotate(deg * Math.PI / 180); c.scale(1, sy); c.translate(-x, -y)
    }
    var leap = Math.min(1, (headroom / unit - 2) / 90)
    c.save()
    if (mirrored && roam > 0 && act === "thinking") { c.translate(padLeft * 2 + 107 * unit + roam, 0); c.scale(-1, 1) }
    c.translate(padLeft + (act === "thinking" ? p.gx : spot) * roam, height)
    c.scale(unit, unit)
    c.translate(0, -86 + p.gy * leap)

    // Legs stretch as he leans; the ground cuts them off.
    c.save()
    c.beginPath(); c.rect(-20, -50, 160, 136); c.clip()
    var legs = [[11, p.r0, p.s0], [32, p.r1, p.s1], [64, p.r2, p.s2], [85, p.r3, p.s3]]
    for (var i = 0; i < 4; i++) {
      c.save()
      around(legs[i][0] + 5.5, p.hip ? 60 : 86, legs[i][1], legs[i][2])
      rect(legs[i][0], 60, 11, 26, 0)
      c.restore()
    }
    c.restore()

    c.translate(p.bx, p.by)
    around(53, 65, p.rot, 1)
    rect(11, 0, 85, 65, 0)
    rect(85, 21 + p.hy, 22, 23, 0)
    rect(0, 21 + p.hy, 22, 23, 0)
    rect(75 + p.ex, 11 + p.ey, 11, 11, 1)
    rect(21 + p.ex, 11 + p.ey, 11, 11, 1)
    c.restore()
  }
}
