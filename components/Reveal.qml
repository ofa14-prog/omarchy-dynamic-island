import QtQuick

// One piece of a page's entrance, as on Home: when the page opens (trigger
// turns true) the piece waits its delay, then comes in from an offset, a
// scale and transparent, with a little overshoot. Put it inside the item
// it moves and hand the item its transform:
//
//   Reveal { id: rv; trigger: page.shown; delay: 80; dy: 14 }
//   transform: rv.move
//
// The item's opacity is taken over only while it plays.
Item {
  id: r

  property bool trigger: false
  property int delay: 0
  property int duration: 560
  property real dx: 0
  property real dy: 14
  property real fromScale: 1
  property real fromRotation: 0
  property real fromOpacity: 0
  property real overshoot: 1.2
  property Item target: parent

  // 0 → 1 while it plays.
  property real p: 1
  readonly property real eased: p
  readonly property list<QtObject> move: [
    Scale {
      origin.x: r.target ? r.target.width / 2 : 0
      origin.y: r.target ? r.target.height / 2 : 0
      xScale: r.fromScale + (1 - r.fromScale) * r.p
      yScale: xScale
    },
    Rotation {
      origin.x: r.target ? r.target.width / 2 : 0
      origin.y: r.target ? r.target.height / 2 : 0
      angle: r.fromRotation * (1 - r.p)
    },
    Translate { x: r.dx * (1 - r.p); y: r.dy * (1 - r.p) }
  ]
  signal started()

  width: 0; height: 0
  visible: false

  function play() {
    if (Theme.reduceMotion) { p = 1; return }
    anim.stop()
    p = 0
    anim.start()
  }
  onTriggerChanged: if (trigger) play()

  SequentialAnimation {
    id: anim
    PauseAnimation { duration: r.delay }
    ScriptAction { script: r.started() }
    NumberAnimation {
      target: r; property: "p"; from: 0; to: 1
      duration: r.duration
      easing.type: Easing.OutBack
      easing.overshoot: r.overshoot
    }
  }
  Binding {
    target: r.target
    property: "opacity"
    value: r.fromOpacity + (1 - r.fromOpacity) * Math.max(0, Math.min(1, r.p * 1.6))
    when: r.p < 1 && r.target !== null
    restoreMode: Binding.RestoreBindingOrValue
  }
}
