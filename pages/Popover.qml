import QtQuick
import QtQuick.Effects
import "../components"

// A small popover card for the Home page's flag and palette: an opaque
// sheet with a title, a soft shadow and a little arrow on its right edge
// pointing at the button that opened it. It grows out of that arrow and
// fades in; closing, it shrinks back into it.
Item {
  id: pop

  property bool open: false
  property string title: ""
  // Where the arrow points, in this item's y (the opening button's centre).
  property real arrowY: 26
  default property alias content: body.data

  width: 228
  height: body.y + body.childrenRect.height + 10

  opacity: open ? 1 : 0
  visible: opacity > 0.01
  scale: open ? 1 : 0.88
  transformOrigin: Item.Right
  Behavior on opacity { NumberAnimation { duration: Theme.ms(150); easing.type: Easing.OutCubic } }
  Behavior on scale {
    enabled: !Theme.reduceMotion
    SpringAnimation { spring: 5.5; damping: 0.5; epsilon: 0.004 }
  }

  RectangularShadow {
    anchors.fill: sheet
    radius: sheet.radius
    blur: 24
    offset.y: 8
    color: Qt.rgba(0, 0, 0, Theme.light ? 0.16 : 0.5)
  }

  // The arrow: a square turned 45°, half under the sheet.
  Rectangle {
    width: 12; height: 12
    x: sheet.width - 7
    y: Math.max(14, Math.min(sheet.height - 26, pop.arrowY - 6))
    rotation: 45
    color: sheet.color
    border.width: 1
    border.color: Theme.edge
  }

  Rectangle {
    id: sheet
    anchors.fill: parent
    radius: 18
    color: Qt.tint(Theme.bg, Theme.fill)
    border.width: 1
    border.color: Theme.edge
  }
  // Covers the arrow's inner half, so it joins the sheet without a seam.
  Rectangle {
    width: 8; height: 14
    x: sheet.width - 9
    y: Math.max(14, Math.min(sheet.height - 26, pop.arrowY - 6)) - 1
    color: sheet.color
  }

  Label {
    id: titleLabel
    x: 16
    y: 12
    width: parent.width - 32
    text: pop.title
    font.pixelSize: 12
    strong: true
    color: Theme.secondary
  }

  Item {
    id: body
    x: 8
    y: titleLabel.y + titleLabel.height + 8
    width: parent.width - 16
    height: childrenRect.height
  }
}
