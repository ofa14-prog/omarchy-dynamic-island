import QtQuick

// The language button's flag: a small rectangular flag waving in a breeze
// (shaders/wave.frag), drawn from inline SVG like Flag.qml. `code` is a
// language code: en, es, ru, tr. The wave only runs while `running`.
Item {
  id: flag

  property string code: "en"
  property int flagWidth: 34
  property bool running: true
  // Stronger for a moment (hover, a click), then back to a breeze.
  property real gust: 0
  Behavior on gust { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

  readonly property int flagHeight: Math.round(flagWidth * 2 / 3)
  readonly property real padPx: 4
  width: flagWidth
  height: flagHeight + padPx * 2
  Accessible.ignored: true

  // The Turkish star: five points around (cx, cy), one toward the crescent.
  function star(cx, cy, r) {
    var pts = []
    for (var i = 0; i < 10; i++) {
      var a = Math.PI + i * Math.PI / 5
      var rr = i % 2 === 0 ? r : r * 0.382
      pts.push((cx + rr * Math.cos(a)).toFixed(2) + "," + (cy + rr * Math.sin(a)).toFixed(2))
    }
    return "<polygon fill='#fff' points='" + pts.join(" ") + "'/>"
  }
  readonly property var bodies: ({
    en: "<rect width='60' height='40' fill='#012169'/>"
      + "<path d='M0,0 60,40 M60,0 0,40' stroke='#fff' stroke-width='8'/>"
      + "<path d='M0,0 60,40 M60,0 0,40' stroke='#C8102E' stroke-width='3'/>"
      + "<path d='M30,0v40M0,20h60' stroke='#fff' stroke-width='12'/>"
      + "<path d='M30,0v40M0,20h60' stroke='#C8102E' stroke-width='7'/>",
    es: "<rect width='60' height='40' fill='#AA151B'/><rect y='10' width='60' height='20' fill='#F1BF00'/>",
    ru: "<rect width='60' height='13.34' fill='#fff'/><rect y='13.33' width='60' height='13.34' fill='#0039A6'/>"
      + "<rect y='26.66' width='60' height='13.34' fill='#D52B1E'/>",
    tr: "<rect width='60' height='40' fill='#E30A17'/><circle cx='22' cy='20' r='10' fill='#fff'/>"
      + "<circle cx='24.5' cy='20' r='8' fill='#E30A17'/>" + star(34, 20, 5)
  })

  Image {
    id: cloth
    width: flag.flagWidth
    height: flag.flagHeight
    visible: false
    smooth: true
    // Rasterized at the screen's density (sourceSize is logical).
    sourceSize: Qt.size(flag.flagWidth * 2, flag.flagHeight * 2)
    source: "data:image/svg+xml;utf8," + encodeURIComponent(
      "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 60 40' preserveAspectRatio='none'>"
      + (flag.bodies[flag.code] || flag.bodies.en) + "</svg>")
  }

  ShaderEffect {
    anchors.fill: parent
    property variant source: cloth
    property real t: 0
    property real amp: (1.6 + flag.gust * 2.2) / flag.height
    property real pad: flag.padPx / flag.height
    fragmentShader: Qt.resolvedUrl("../shaders/wave.frag.qsb")
    NumberAnimation on t {
      running: flag.running && !Theme.reduceMotion && flag.visible
      loops: Animation.Infinite
      from: 0; to: Math.PI * 2
      duration: 1500
    }
  }
}
