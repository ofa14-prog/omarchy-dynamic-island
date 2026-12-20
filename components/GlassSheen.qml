import QtQuick

// Liquid Glass body for a surface (button, tile, card, row, popup): its
// fill, a soft highlight across the top and a hairline edge light that is
// brightest on top and fades smoothly down the sides. Drawn only with the Liquid Glass theme, behind
// the surface's content.
//
// It reacts like Apple's interactive glass:
//   hover  the body swells a few pixels like a water balloon (a soft
//          overshoot) and a small glint follows the pointer;
//   press  the glass lifts (swells further) and light blooms out from the
//          touch point across the whole surface, brightest along the edge;
//          dragging while pressed stretches it a little toward the pointer;
//   let go it settles back with a jelly wobble and the light fades.
// Only this body moves; the surface's text and icons stay put and sharp,
// and nothing around it shifts. The pointer is tracked passively here; a
// surface whose own MouseArea takes the events passes it in (`pointer`).
//
// takeFill: the body draws the surface's fill itself (the surface's own
// color is cleared while glass is on), so the fill swells with it and hover
// adds no extra layer. Set on hoverable surfaces, with `fill` the resting
// (or selected) color.
Item {
  id: sheen

  property real radius: parent ? parent.radius || 0 : 0
  property real strength: 1          // 0..1, e.g. lower for small rows
  property bool lit: false           // hovered: swell
  property bool pressed: false       // pressed: lift
  property bool takeFill: false
  // Apple-style "interactive glass" (swell, glint, bloom). Off: hover and
  // press look as in the plain themes (a lighter fill, the surface's own
  // scale), which is what every surface uses now.
  property bool interactive: false
  property color fill: Theme.fill
  readonly property real k: strength

  // Where the pointer is, in the surface's coordinates. A surface whose
  // MouseArea sits above the glass (and so takes the events) passes it in;
  // otherwise the glass tracks it passively itself.
  property var pointer: null
  readonly property bool touching: pressed || touch.active
  readonly property bool hovering: lit || hover.hovered
  readonly property point at: pointer ? pointer
    : touch.active ? Qt.point(touch.point.position.x - inflate, touch.point.position.y - inflate)
    : hover.hovered ? Qt.point(hover.point.position.x - inflate, hover.point.position.y - inflate)
    : Qt.point(parent ? parent.width / 2 : 0, parent ? parent.height * 0.3 : 0)

  readonly property real target: Theme.reduceMotion || !interactive ? 0 : touching ? 3.4 : hovering ? 2.6 : 0
  property real inflate: target
  Behavior on inflate {
    enabled: !Theme.reduceMotion
    SpringAnimation { spring: 5.5; damping: 0.26; epsilon: 0.02 }
  }

  // Elastic pull toward the pointer while pressed (a few px at most).
  readonly property real pullX: interactive && touching && !Theme.reduceMotion && parent ? Math.max(-3, Math.min(3, (at.x - parent.width / 2) * 0.06)) : 0
  readonly property real pullY: interactive && touching && !Theme.reduceMotion && parent ? Math.max(-2, Math.min(2, (at.y - parent.height / 2) * 0.06)) : 0
  property real dx: pullX
  property real dy: pullY
  Behavior on dx { enabled: !Theme.reduceMotion; SpringAnimation { spring: 4; damping: 0.3; epsilon: 0.05 } }
  Behavior on dy { enabled: !Theme.reduceMotion; SpringAnimation { spring: 4; damping: 0.3; epsilon: 0.05 } }

  visible: Theme.glass
  z: -1
  anchors.fill: parent
  anchors.margins: -inflate
  transform: Translate { x: sheen.dx; y: sheen.dy }

  HoverHandler { id: hover; enabled: sheen.visible && sheen.interactive }
  PointHandler { id: touch; enabled: sheen.visible && sheen.interactive; acceptedButtons: Qt.LeftButton }

  // The surface's own fill steps aside so the swelling body carries it.
  Binding {
    target: sheen.parent
    property: "color"
    value: "transparent"
    when: sheen.visible && sheen.takeFill
    restoreMode: Binding.RestoreBinding
  }

  readonly property real r: Math.max(0, sheen.radius + inflate)

  // Fill.
  Rectangle {
    anchors.fill: parent
    radius: sheen.r
    visible: sheen.takeFill
    color: sheen.fill
  }
  // Hover and press, as in the plain themes: the fill steps up a shade.
  Rectangle {
    anchors.fill: parent
    radius: sheen.r
    color: Theme.inkColor
    opacity: sheen.pressed ? (Theme.light ? 0.12 : 0.18) : sheen.lit ? (Theme.light ? 0.055 : 0.09) : 0
    visible: opacity > 0.001
    Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
  }
  // Highlight across the top: a soft wash that thins out by the middle.
  Rectangle {
    anchors.fill: parent
    radius: sheen.r
    gradient: Gradient {
      GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, (Theme.light ? 0.26 : 0.06) * sheen.k) }
      GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, (Theme.light ? 0.06 : 0.01) * sheen.k) }
      GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, (Theme.light ? 0.02 : 0.04) * sheen.k) }
    }
  }
  // Touch light (shaders/glow.frag): a glint under the pointer on hover,
  // a bloom from the touch point on press. Drawn only while it shows.
  ShaderEffect {
    id: glow
    anchors.fill: parent
    // 0 = off, ~0.45 = hover glint, 1 = pressed bloom.
    property real level: Theme.reduceMotion || !sheen.interactive ? 0 : sheen.touching ? 1 : sheen.hovering ? 0.45 : 0
    Behavior on level {
      NumberAnimation { duration: glow.level > 0.5 ? Theme.ms(140) : Theme.ms(420); easing.type: Easing.OutCubic }
    }
    visible: level > 0.01
    readonly property size size: Qt.size(width, height)
    readonly property real radius: sheen.r
    readonly property point center: Qt.point(sheen.at.x + sheen.inflate, sheen.at.y + sheen.inflate)
    // The glint stays small; the bloom grows past the far corner.
    readonly property real spread: Math.max(14, Math.min(width, height) * 0.7)
      + Math.max(0, level - 0.45) / 0.55 * Math.hypot(width, height)
    readonly property color color: Qt.rgba(1, 1, 1, (Theme.light ? 0.38 : 0.30) * level * sheen.k)
    readonly property real rim: 0.6 + 0.9 * level
    fragmentShader: Qt.resolvedUrl("../shaders/glow.frag.qsb")
  }
  // Edge light: one hairline ring, brightest along the top and easing out
  // down the sides (shaders/rim.frag), so it never ends in a hard step.
  ShaderEffect {
    anchors.fill: parent
    readonly property size size: Qt.size(width, height)
    readonly property real radius: sheen.r
    readonly property color light: Qt.rgba(1, 1, 1, (Theme.light ? 0.5 : 0.17) * sheen.k)
    readonly property color edge: Theme.light ? Qt.rgba(0, 0, 0, 0.06 * sheen.k) : Qt.rgba(1, 1, 1, 0.05 * sheen.k)
    readonly property real reach: 0.7
    fragmentShader: Qt.resolvedUrl("../shaders/rim.frag.qsb")
  }
}
