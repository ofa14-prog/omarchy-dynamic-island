import QtQuick
import "../components"

// File shelf, as a clothesline. Files hang from a line with clothespins,
// each as a polaroid: the picture itself, or a coloured card for its kind.
// The line sags with how full the shelf is, and further while files are
// dragged over the island. A new file drops onto the line and swings; the
// cards sway when the line is scrolled and when the page opens. Drop files
// onto the island to hang them; drag them back out, click to copy,
// double-click to open, right-click to show in Files, × to take one down.
Page {
  id: page

  property var island
  readonly property var shelf: island.shelf

  implicitHeight: 196

  onShownChanged: {
    if (!shown) return
    shelf.pruneMissing()
    if (!Theme.reduceMotion) { page.breeze(); page.ropeKick = 16; ropeBack.restart() }
  }
  readonly property bool allCopied: allCopiedTimer.running
  Timer { id: allCopiedTimer; interval: 1400 }
  // "Clear shelf" asks twice: the second click within 3 s empties it.
  readonly property bool confirmClear: confirmTimer.running
  Timer { id: confirmTimer; interval: 3000 }

  // A gust: every card swings, one after another.
  signal breeze()

  // ---- the line
  readonly property real lineTop: 14
  readonly property real sag: 8 + shelf.fullness * 16 + (island.dragHover ? 12 : 0) + ropeKick
  // Opening the page the line is plucked: it dips and wobbles back.
  property real ropeKick: 0
  Timer { id: ropeBack; interval: 70; onTriggered: page.ropeKick = 0 }
  property real sagShown: sag
  Behavior on sagShown { SpringAnimation { spring: 3; damping: 0.22; epsilon: 0.05 } }
  // Height of the line at x (page coordinates): a gentle curve.
  function lineY(x) {
    var u = Math.max(-1, Math.min(1, 2 * x / width - 1))
    return lineTop + sagShown * (1 - u * u)
  }
  onSagShownChanged: rope.requestPaint()
  onWidthChanged: rope.requestPaint()

  Canvas {
    id: rope
    anchors.fill: parent
    z: 1
    readonly property color col: island.dragHover ? Theme.blue : Theme.ink(Theme.light ? 0.45 : 0.5)
    onColChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      ctx.lineCap = "round"
      // The hooks at the ends.
      ctx.fillStyle = col
      ctx.beginPath(); ctx.arc(4, page.lineTop, 3.5, 0, Math.PI * 2); ctx.fill()
      ctx.beginPath(); ctx.arc(width - 4, page.lineTop, 3.5, 0, Math.PI * 2); ctx.fill()
      // The twisted line: two strands.
      for (var k = 0; k < 2; k++) {
        ctx.strokeStyle = k === 0 ? col : Qt.rgba(1, 1, 1, Theme.light ? 0.5 : 0.18)
        ctx.lineWidth = k === 0 ? 2 : 0.8
        ctx.beginPath()
        for (var x = 4; x <= width - 4; x += 6) {
          var y = page.lineY(x) + (k === 1 ? -0.4 : 0)
          if (x === 4) ctx.moveTo(x, y); else ctx.lineTo(x, y)
        }
        ctx.stroke()
      }
    }
  }

  // A clothespin.
  component Pin: Item {
    property bool open: false
    width: 10; height: 20
    Rectangle {
      x: 0; y: 0; width: 4.5; height: 20; radius: 2
      rotation: parent.open ? -10 : 0
      transformOrigin: Item.Bottom
      color: "#c89a63"
      border.width: 0.6; border.color: "#8a6338"
      Behavior on rotation { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.05 } }
    }
    Rectangle {
      x: 5.5; y: 0; width: 4.5; height: 20; radius: 2
      rotation: parent.open ? 10 : 0
      transformOrigin: Item.Bottom
      color: "#d7ab72"
      border.width: 0.6; border.color: "#8a6338"
      Behavior on rotation { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.05 } }
    }
    Rectangle {          // the spring
      x: 1; y: 9; width: 8; height: 2.4; radius: 1.2
      color: "#9da0a6"
    }
  }

  // ---- empty: the line with spare pins, waiting
  Repeater {
    model: shelf.count === 0 ? 4 : 0
    delegate: Pin {
      required property int index
      readonly property real px: page.width * (0.2 + index * 0.2)
      x: px - width / 2
      y: page.lineY(px) - 8
      z: 2
      open: island.dragHover
      rotation: sway
      transformOrigin: Item.Top
      property real sway: 0
      Behavior on sway { SpringAnimation { spring: 2.2; damping: 0.1; epsilon: 0.05 } }
      Connections {
        target: page
        function onBreeze() { kickTimer.interval = 40 + index * 90; kickTimer.restart() }
      }
      Timer { id: kickTimer; onTriggered: { parent.sway = 14; back.restart() } }
      Timer { id: back; interval: 60; onTriggered: parent.sway = 0 }
    }
  }
  Column {
    visible: shelf.count === 0
    Reveal { id: rvEmpty; trigger: page.shown; delay: 120; dy: 16 }
    transform: rvEmpty.move
    anchors.horizontalCenter: parent.horizontalCenter
    y: page.lineTop + page.sag + 34
    spacing: 10
    Label {
      anchors.horizontalCenter: parent.horizontalCenter
      text: island.dragHover ? I18n.t("Rafa bırak") : I18n.t("Dosyaları buraya sürükle")
      font.pixelSize: 15
      strong: true
      color: island.dragHover ? Theme.blue : Theme.secondary
    }
    IslandButton {
      anchors.horizontalCenter: parent.horizontalCenter
      visible: !island.dragHover
      size: 32
      icon: "plus"
      text: I18n.t("Yapıştır")
      hint: "Ctrl+V"
      fontSize: 13
      accessibleName: I18n.t("Panodakini rafa ekle")
      onClicked: shelf.addFromClipboard()
    }
  }

  // ---- the hanging files
  ListView {
    id: list
    visible: shelf.count > 0
    z: 2
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.leftMargin: 10
    anchors.rightMargin: 10
    y: 0
    height: 154
    orientation: ListView.Horizontal
    spacing: 10
    clip: true
    model: shelf.model
    boundsBehavior: Flickable.StopAtBounds
    activeFocusOnTab: true
    keyNavigationEnabled: true
    // Up/down wheel steps the island's tabs as everywhere else on it;
    // sideways (touchpad) or Shift+wheel scrolls the files.
    WheelHandler {
      onWheel: event => {
        var sideways = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
        if (sideways || (event.modifiers & Qt.ShiftModifier)) {
          var d = sideways ? event.angleDelta.x : event.angleDelta.y
          list.contentX = Math.max(0, Math.min(Math.max(0, list.contentWidth - list.width), list.contentX - d / 2))
        } else
          page.island.wheelTabs(event)
      }
    }
    // Scrolling the line swings the cards against the motion.
    property real lastX: 0
    property real drift: 0
    onContentXChanged: { drift = Math.max(-14, Math.min(14, (contentX - lastX) * 0.9)); lastX = contentX; calm.restart() }
    Timer { id: calm; interval: 70; onTriggered: list.drift = 0 }

    Keys.onReturnPressed: if (currentItem) shelf.open(currentItem.path)
    Keys.onEnterPressed: if (currentItem) shelf.open(currentItem.path)
    Keys.onDeletePressed: if (currentItem) shelf.remove(currentItem.path)
    Keys.onSpacePressed: if (currentItem && shelf.copyFile(currentItem.path)) currentItem.flashCopied()

    Accessible.role: Accessible.List
    Accessible.name: I18n.t("Raf, ") + I18n.count(shelf.count, "file")

    // A new file drops onto the line from above and bounces on it; one taken
    // down falls away.
    add: Transition {
      enabled: !Theme.reduceMotion
      NumberAnimation { property: "drop"; from: -150; to: 0; duration: 620; easing.type: Easing.OutBounce }
      NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
    }
    remove: Transition {
      enabled: !Theme.reduceMotion
      ParallelAnimation {
        NumberAnimation { property: "drop"; to: 170; duration: 360; easing.type: Easing.InCubic }
        NumberAnimation { property: "opacity"; to: 0; duration: 360; easing.type: Easing.InCubic }
      }
    }
    displaced: Transition {
      NumberAnimation { properties: "x"; duration: Theme.ms(320); easing.type: Easing.OutBack }
    }

    delegate: Item {
      id: tile
      required property int index
      required property string path
      required property string name
      required property string ext
      required property bool isImage
      width: 84
      height: list.height
      property real drop: 0

      function flashCopied() { copied.restart() }

      Accessible.role: Accessible.ListItem
      Accessible.name: tile.name

      readonly property string kind: tile.isImage ? "image"
        : tile.ext === "" ? "folder"
        : tile.ext === "pdf" ? "pdf"
        : ["zip", "tar", "gz", "xz", "7z", "zst", "rar"].indexOf(tile.ext) !== -1 ? "zip"
        : ["mp3", "flac", "wav", "ogg", "m4a", "opus"].indexOf(tile.ext) !== -1 ? "audio"
        : ["mp4", "mkv", "webm", "mov", "avi"].indexOf(tile.ext) !== -1 ? "video"
        : ["txt", "md", "doc", "docx", "odt", "rtf"].indexOf(tile.ext) !== -1 ? "text"
        : ["js", "ts", "py", "qml", "c", "cpp", "h", "rs", "go", "sh", "lua", "json", "html", "css", "toml", "yaml", "yml"].indexOf(tile.ext) !== -1 ? "code"
        : "file"
      readonly property color hue: ({ folder: "#4f8ff7", pdf: "#ef5b4c", zip: "#a879e8", audio: "#f2558b",
        video: "#f29a38", text: "#6e7787", code: "#2fbf8f", file: "#7d8796", image: "#7d8796" })[kind]
      readonly property string glyph: ({ folder: "folder", pdf: "file-pdf", zip: "file-zip", audio: "music",
        video: "video", text: "file", code: "file", file: "file", image: "image" })[kind]

      // Where the line is above this card.
      readonly property real pinX: x - list.contentX + width / 2 + list.x
      readonly property real pinY: page.lineY(pinX) - list.y

      // The swing: against scrolling, on hover, and in a gust.
      property real kick: 0
      property real swing: -list.drift * 0.8 + kick + (tileMouse.containsMouse ? 3 : 0)
      Behavior on swing {
        enabled: !Theme.reduceMotion
        SpringAnimation { spring: 2.4; damping: 0.09; epsilon: 0.04 }
      }
      Connections {
        target: page
        function onBreeze() {
          gust.interval = 60 + tile.index * 70; gust.restart()
          // Each card is hung again, one after another, from above.
          tile.drop = -130; tile.opacity = 0; hangIn.restart()
        }
      }
      SequentialAnimation {
        id: hangIn
        PauseAnimation { duration: tile.index * 60 }
        ParallelAnimation {
          NumberAnimation { target: tile; property: "drop"; to: 0; duration: 640; easing.type: Easing.OutBounce }
          NumberAnimation { target: tile; property: "opacity"; to: 1; duration: 180 }
        }
      }
      Timer { id: gust; onTriggered: { tile.kick = (tile.index % 2 ? -9 : 9); settle.restart() } }
      Timer { id: settle; interval: 50; onTriggered: tile.kick = 0 }

      Item {
        id: hanger
        x: 0
        y: tile.pinY + tile.drop
        width: tile.width
        height: 130
        rotation: tile.swing
        transformOrigin: Item.Top

        Pin {
          x: hanger.width / 2 - width / 2
          y: -8
          z: 3
          open: tileMouse.pressed
        }

        // The polaroid.
        Rectangle {
          id: card
          y: 4
          width: tile.width; height: 104
          radius: 3
          color: Theme.light ? "#ffffff" : "#efebe3"
          antialiasing: true
          scale: tileMouse.pressed ? 0.95 : tileMouse.containsMouse ? 1.04 : 1
          Behavior on scale { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.003 } }
          // A soft shadow under the card.
          Rectangle {
            z: -1
            x: 3; y: 4
            width: parent.width; height: parent.height
            radius: 3
            color: Qt.rgba(0, 0, 0, Theme.light ? 0.12 : 0.35)
          }

          // The picture.
          Rectangle {
            id: picture
            x: 6; y: 6
            width: parent.width - 12; height: 68
            radius: 1.5
            clip: true
            gradient: Gradient {
              GradientStop { position: 0; color: Qt.lighter(tile.hue, 1.15) }
              GradientStop { position: 1; color: Qt.darker(tile.hue, 1.25) }
            }
            Art {
              anchors.fill: parent
              radius: 1.5
              visible: tile.isImage
              source: tile.isImage ? shelf.fileUrl(tile.path) : ""
              placeholder: "image"
            }
            Icon {
              anchors.centerIn: parent
              anchors.verticalCenterOffset: tile.ext !== "" ? -6 : 0
              visible: !tile.isImage
              name: tile.glyph
              size: 26
              color: "#ffffff"
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom
              anchors.bottomMargin: 5
              visible: !tile.isImage && tile.ext !== ""
              text: tile.ext.toUpperCase()
              textFormat: Text.PlainText
              font.family: Theme.raceFont
              font.pixelSize: 12
              color: Qt.rgba(1, 1, 1, 0.9)
            }
          }
          // The caption, on the polaroid's wide bottom edge.
          Text {
            anchors.top: picture.bottom
            anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 10
            horizontalAlignment: Text.AlignHCenter
            text: tile.name
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            font.pixelSize: 11
            font.italic: true
            color: "#3a3a40"
          }

          // Remove (hover reveals it).
          IslandButton {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: -6
            size: 22
            iconSize: 12
            icon: "x"
            fillColor: Theme.chip
            opacity: tileMouse.containsMouse || hovered ? 1 : 0
            visible: opacity > 0
            z: 4
            accessibleName: tile.name + I18n.t(" dosyasını raftan kaldır")
            onClicked: shelf.remove(tile.path)
            Behavior on opacity { NumberAnimation { duration: Theme.ms(120) } }
          }

          MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            drag.target: dragProxy
            // Click: copy the file. Double-click: open it. Right-click: show it
            // in Files. A single click waits out the double-click interval.
            onClicked: mouse => {
              if (mouse.button === Qt.RightButton) { shelf.reveal(tile.path); return }
              singleClick.restart()
            }
            onDoubleClicked: mouse => {
              if (mouse.button !== Qt.LeftButton) return
              singleClick.stop()
              shelf.open(tile.path)
            }
          }
          Timer {
            id: singleClick
            interval: Qt.styleHints.mouseDoubleClickInterval + 30
            onTriggered: if (shelf.copyFile(tile.path)) { copied.restart(); tile.kick = 6; settle.restart() }
          }
          // "Copied" stamp over the card for a moment.
          Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Qt.rgba(0.19, 0.82, 0.35, 0.25)
            border.width: 1.5
            border.color: Theme.green
            opacity: copied.running ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
            Icon { anchors.centerIn: parent; anchors.verticalCenterOffset: -12; name: "check"; size: 26; color: Theme.green }
            Timer { id: copied; interval: 1100 }
          }

          // Dragging the card hands a real file URI to whatever app is under
          // the pointer (browser upload, chat, Files, editor…).
          Item {
            id: dragProxy
            width: 1; height: 1
            Drag.active: tileMouse.drag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": shelf.uriList([{ path: tile.path }]) })
            Drag.onDragFinished: dropAction => { dragProxy.x = 0; dragProxy.y = 0 }
          }
        }
      }
    }
  }

  // Where you are on a line longer than the island.
  Rectangle {
    id: scrollHint
    readonly property real span: Math.max(1, list.contentWidth)
    visible: shelf.count > 0 && list.contentWidth > list.width + 1
    anchors.top: list.bottom
    anchors.topMargin: -4
    x: list.x + list.contentX / span * list.width
    width: Math.max(16, list.width * list.width / span)
    height: 3
    radius: 1.5
    color: Theme.tertiary
    opacity: 0.6
  }

  // Dragging files over: the whole page glows.
  Rectangle {
    anchors.fill: parent
    anchors.bottomMargin: 2
    z: 0
    radius: 18
    color: island.dragHover ? Qt.rgba(0.04, 0.52, 1, 0.10) : "transparent"
    border.width: island.dragHover ? 1.5 : 0
    border.color: Theme.blue
    Behavior on color { ColorAnimation { duration: Theme.ms(160) } }
  }

  Row {
    z: 3
    Reveal { id: rvButtons; trigger: page.shown; delay: 220; dy: 14; fromScale: 0.85 }
    transform: rvButtons.move
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 2
    anchors.horizontalCenter: parent.horizontalCenter
    visible: shelf.count > 0
    spacing: 8
    IslandButton {
      size: 32
      icon: "plus"
      text: I18n.t("Yapıştır")
      hint: "Ctrl+V"
      fontSize: 13
      accessibleName: I18n.t("Panodakini rafa ekle")
      onClicked: shelf.addFromClipboard()
    }
    // Copy all: every file on the clipboard as files (paste them anywhere at
    // once); right-click copies their paths as text.
    IslandButton {
      size: 32
      icon: page.allCopied ? "check" : "copy"
      text: page.allCopied ? I18n.t("Kopyalandı") : I18n.t("Hepsini kopyala")
      fontSize: 13
      tint: page.allCopied ? Theme.green : Theme.fg
      accessibleName: I18n.t("Raftaki tüm dosyaları panoya kopyala")
      hint: I18n.t("Sağ tık: yolları kopyala")
      onClicked: if (shelf.copyFiles()) allCopiedTimer.restart()
      onRightClicked: shelf.copyPaths()
    }
    IslandButton {
      size: 32
      icon: "trash"
      text: page.confirmClear ? I18n.t("Emin misin?") : I18n.t("Rafı boşalt")
      fontSize: 13
      tint: Theme.red
      accessibleName: I18n.t("Raftaki tüm öğeleri kaldır (eklenen dosyalar silinmez; yapıştırılan görsel ve metinler silinir)")
      onClicked: {
        if (page.confirmClear) { confirmTimer.stop(); shelf.clear() }
        else confirmTimer.restart()
      }
    }
  }
}
