import QtQuick

// Claude Code's status-verb shimmer: a three-character band of lighter color
// sweeps left to right across the text ("W[hat]chamacalliting…").
Text {
  id: shimmer

  property string label: ""
  property bool running: true
  property color baseColor: Theme.claude
  property color glowColor: Theme.claudeGlow
  property int band: 3
  property int pos: -band

  renderType: Text.NativeRendering
  textFormat: Text.PlainText
  font.family: Theme.font
  font.pixelSize: 14
  color: baseColor
  elide: Text.ElideRight
  maximumLineCount: 1
  verticalAlignment: Text.AlignVCenter

  // The label is untrusted (agent tool names and messages), so it is always
  // PlainText: the lighter band is a clipped second Text laid over the base
  // one, never markup.
  text: label

  readonly property bool shimmering: running && !Theme.reduceMotion
  readonly property int a: Math.max(0, Math.min(label.length, pos))
  readonly property int b: Math.max(0, Math.min(label.length, pos + band))

  TextMetrics { id: pre; font: shimmer.font; text: shimmer.label.substring(0, shimmer.a) }
  TextMetrics { id: mid; font: shimmer.font; text: shimmer.label.substring(shimmer.a, shimmer.b) }

  Item {
    id: bandClip
    visible: shimmer.shimmering && shimmer.b > shimmer.a
    x: pre.advanceWidth
    width: Math.min(mid.advanceWidth, Math.max(0, shimmer.width - x))
    height: shimmer.height
    clip: true
    Text {
      x: -bandClip.x
      width: shimmer.width
      height: shimmer.height
      text: shimmer.label
      textFormat: Text.PlainText
      renderType: Text.NativeRendering
      font: shimmer.font
      color: shimmer.glowColor
      elide: Text.ElideRight
      maximumLineCount: 1
      verticalAlignment: Text.AlignVCenter
    }
  }

  Accessible.name: label

  Timer {
    interval: 80
    repeat: true
    running: shimmer.running && shimmer.visible && !Theme.reduceMotion
    onTriggered: shimmer.pos = shimmer.pos >= shimmer.label.length + shimmer.band ? -shimmer.band : shimmer.pos + 1
  }
}
