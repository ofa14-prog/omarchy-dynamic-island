import QtQuick
import "../components"

// File shelf. Drop onto the island to park files; drag them back out, click
// to open, right-click to reveal in Files, × to drop from the shelf.
Page {
  id: page

  property var island
  readonly property var shelf: island.shelf

  implicitHeight: shelf.count === 0 ? 124 : 172

  onShownChanged: if (shown) shelf.pruneMissing()
  readonly property bool allCopied: allCopiedTimer.running
  Timer { id: allCopiedTimer; interval: 1400 }
  // "Clear shelf" asks twice: the second click within 3 s empties it.
  readonly property bool confirmClear: confirmTimer.running
  Timer { id: confirmTimer; interval: 3000 }

  // ---- empty / drop target
  Rectangle {
    anchors.fill: parent
    anchors.bottomMargin: 4
    visible: shelf.count === 0 || island.dragHover
    z: 2
    radius: 18
    color: island.dragHover ? Qt.rgba(0.04, 0.52, 1, 0.16) : "transparent"
    border.width: 1.5
    border.color: island.dragHover ? Theme.blue : Theme.fill
    Behavior on color { ColorAnimation { duration: Theme.ms(160) } }

    Column {
      anchors.centerIn: parent
      spacing: 6
      Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        name: "shelf"
        size: 30
        color: island.dragHover ? Theme.blue : Theme.secondary
        scale: island.dragHover ? 1.15 : 1
        Behavior on scale {
          enabled: !Theme.reduceMotion
          SpringAnimation { spring: 4; damping: 0.3; epsilon: 0.005 }
        }
      }
      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: island.dragHover ? I18n.t("Rafa bırak") : I18n.t("Dosyaları buraya sürükle")
        font.pixelSize: 14
        strong: true
        color: island.dragHover ? Theme.fg : Theme.secondary
      }
      // Mouse-only way to paste what is on the clipboard.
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
  }

  // ---- items
  ListView {
    id: list
    visible: shelf.count > 0
    anchors.left: parent.left
    anchors.right: parent.right
    height: 110
    orientation: ListView.Horizontal
    spacing: 8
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

    Keys.onReturnPressed: if (currentItem) shelf.open(currentItem.path)
    Keys.onEnterPressed: if (currentItem) shelf.open(currentItem.path)
    Keys.onDeletePressed: if (currentItem) shelf.remove(currentItem.path)
    Keys.onSpacePressed: if (currentItem && shelf.copyFile(currentItem.path)) currentItem.flashCopied()

    Accessible.role: Accessible.List
    Accessible.name: I18n.t("Raf, ") + I18n.count(shelf.count, "file")

    add: Transition {
      enabled: !Theme.reduceMotion
      NumberAnimation { property: "scale"; from: 0.4; to: 1; duration: 320; easing.type: Easing.OutBack }
      NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
    }
    remove: Transition {
      enabled: !Theme.reduceMotion
      NumberAnimation { property: "scale"; to: 0.6; duration: 180; easing.type: Easing.InCubic }
      NumberAnimation { property: "opacity"; to: 0; duration: 160 }
    }
    displaced: Transition {
      NumberAnimation { properties: "x"; duration: Theme.ms(260); easing.type: Easing.OutCubic }
    }

    delegate: Item {
      id: tile
      required property int index
      required property string path
      required property string name
      required property string ext
      required property bool isImage
      width: 86
      height: 110

      function flashCopied() { copied.restart() }

      Accessible.role: Accessible.ListItem
      Accessible.name: tile.name

      Rectangle {
        id: card
        width: 86; height: 74
        radius: 16
        color: tileMouse.containsMouse || tile.ListView.isCurrentItem && list.activeFocus ? Theme.fillHover : Theme.fill
        GlassSheen { takeFill: true; fill: tile.ListView.isCurrentItem && list.activeFocus ? Theme.fillHover : Theme.fill; lit: tileMouse.containsMouse }
        scale: tileMouse.pressed ? 0.94 : 1
        Behavior on scale {
          enabled: !Theme.reduceMotion
          SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
        }

        Art {
          anchors.centerIn: parent
          width: 62; height: 56
          radius: 8
          visible: tile.isImage
          source: tile.isImage ? shelf.fileUrl(tile.path) : ""
          placeholder: "image"
        }
        Column {
          anchors.centerIn: parent
          visible: !tile.isImage
          spacing: 2
          Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: tile.ext === "" ? "folder" : tile.ext === "pdf" ? "file-pdf" : ["zip", "tar", "gz", "xz", "7z", "zst"].indexOf(tile.ext) !== -1 ? "file-zip" : ["mp3", "flac", "wav", "ogg", "m4a"].indexOf(tile.ext) !== -1 ? "music" : ["mp4", "mkv", "webm", "mov"].indexOf(tile.ext) !== -1 ? "video" : "file"
            size: 28
            color: Theme.secondary
          }
          Label {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: tile.ext !== ""
            text: tile.ext.toUpperCase()
            font.pixelSize: 10
            strong: true
            color: Theme.tertiary
          }
        }

        // Remove (hover reveals it).
        IslandButton {
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: 2
          size: 22
          iconSize: 12
          icon: "x"
          fillColor: Theme.chip
          opacity: tileMouse.containsMouse || hovered ? 1 : 0
          visible: opacity > 0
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
          z: -1
        }

        Timer {
          id: singleClick
          interval: Qt.styleHints.mouseDoubleClickInterval + 30
          onTriggered: if (shelf.copyFile(tile.path)) copied.restart()
        }
        // "Copied" badge over the tile for a moment.
        Rectangle {
          anchors.fill: parent
          radius: parent.radius
          color: Qt.rgba(0.19, 0.82, 0.35, 0.22)
          border.width: 1.5
          border.color: Theme.green
          opacity: copied.running ? 1 : 0
          visible: opacity > 0.01
          Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
          Icon { anchors.centerIn: parent; name: "check"; size: 24; color: Theme.green }
          Timer { id: copied; interval: 1100 }
        }

        // Dragging the tile hands a real file URI to whatever app is under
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

      Label {
        anchors.top: card.bottom
        anchors.topMargin: 5
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: tile.name
        font.pixelSize: 12
        elide: Text.ElideMiddle
        color: Theme.secondary
      }
    }
  }

  // Where you are in a shelf wider than the island.
  Rectangle {
    id: scrollHint
    readonly property real span: Math.max(1, list.contentWidth)
    visible: shelf.count > 0 && list.contentWidth > list.width + 1
    anchors.top: list.bottom
    anchors.topMargin: 2
    x: list.contentX / span * list.width
    width: Math.max(16, list.width * list.width / span)
    height: 3
    radius: 1.5
    color: Theme.tertiary
    opacity: 0.6
  }

  Row {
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
