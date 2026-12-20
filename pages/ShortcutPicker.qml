import QtQuick
import "../components"

// Picks the Home page's shortcut cards: the built-ins (browser, files,
// terminal…) and every installed app, with a search field. A row toggles its
// card in the deck; new cards go to the end of the hand. "Sıfırla" puts the
// default hand back.
Rectangle {
  id: picker

  property var island
  property bool open: false
  signal closeRequested()

  radius: 22
  // Opaque: the cards behind would show through a translucent sheet.
  color: Qt.tint(Theme.bg, Theme.fill)
  border.width: 1
  border.color: Theme.edge

  opacity: open ? 1 : 0
  visible: opacity > 0.01
  scale: open ? 1 : 0.96
  Behavior on opacity { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
  Behavior on scale {
    enabled: !Theme.reduceMotion
    SpringAnimation { spring: 5; damping: 0.55; epsilon: 0.004 }
  }

  onOpenChanged: {
    if (open) { search.text = ""; list.positionViewAtBeginning(); search.forceActiveFocus() }
  }

  // Eats clicks and wheel so nothing under the panel reacts.
  MouseArea { anchors.fill: parent; onWheel: wheel => wheel.accepted = true }

  readonly property string query: search.text.trim().toLowerCase()

  // Built-ins first, then installed apps by name (hidden ones left out).
  readonly property var rows: {
    var out = []
    var q = query
    var bs = island.builtinShortcuts
    for (var i = 0; i < bs.length; i++) {
      var b = island.builtinInfo(bs[i])
      if (!b) continue
      if (q && String(b.label).toLowerCase().indexOf(q) === -1) continue
      out.push({ item: { action: bs[i] }, label: b.label, image: b.image || "", icon: b.icon, builtin: true })
    }
    var apps = island.apps.all.slice()
      .filter(e => e && !e.noDisplay && e.name)
      .sort((x, y) => String(x.name).localeCompare(String(y.name)))
    var seen = {}
    for (var j = 0; j < apps.length; j++) {
      var e = apps[j]
      var id = String(e.id || "")
      if (!id || seen[id]) continue
      seen[id] = true
      if (q && String(e.name).toLowerCase().indexOf(q) === -1
          && String(e.genericName || "").toLowerCase().indexOf(q) === -1) continue
      out.push({ item: { app: id }, label: e.name, image: island.apps.iconOf(e), icon: "arrow-up-right", builtin: false,
                 sub: String(e.genericName || "") })
    }
    return out
  }

  // ---- header
  Item {
    id: header
    x: 16
    y: 12
    width: parent.width - 32
    height: 34
    Label {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: I18n.t("Kısayolları düzenle")
      font.pixelSize: 15
      strong: true
    }
    Row {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 6
      IslandButton {
        size: 30
        text: I18n.t("Sıfırla")
        fontSize: 12
        tint: Theme.secondary
        accessibleName: I18n.t("Varsayılan kısayollara dön")
        onClicked: island.setConfig("shortcuts", [])
      }
      IslandButton {
        size: 30
        text: I18n.t("Bitti")
        fontSize: 12
        prominent: true
        tint: Theme.blue
        accessibleName: I18n.t("Bitti")
        onClicked: picker.closeRequested()
      }
    }
  }

  // ---- search
  Rectangle {
    id: searchBox
    x: 16
    anchors.top: header.bottom
    anchors.topMargin: 8
    width: parent.width - 32
    height: 36
    radius: 18
    color: Theme.fill
    Icon {
      id: searchIcon
      x: 12
      anchors.verticalCenter: parent.verticalCenter
      name: "search"
      size: 15
      color: Theme.tertiary
    }
    TextInput {
      id: search
      anchors.left: searchIcon.right
      anchors.leftMargin: 8
      anchors.right: parent.right
      anchors.rightMargin: 14
      anchors.verticalCenter: parent.verticalCenter
      clip: true
      color: Theme.fg
      selectionColor: Theme.blue
      selectedTextColor: Theme.onTint
      selectByMouse: true
      font.family: Theme.font
      font.pixelSize: 13
      renderType: Text.NativeRendering
      maximumLength: 80
      Accessible.role: Accessible.EditableText
      Accessible.name: I18n.t("Uygulama ara")
      Keys.onEscapePressed: event => {
        if (text !== "") text = ""
        else picker.closeRequested()
        event.accepted = true
      }
      Keys.onReturnPressed: event => {
        if (picker.rows.length) island.toggleShortcut(picker.rows[0].item)
        event.accepted = true
      }
      Text {
        anchors.fill: parent
        verticalAlignment: Text.AlignVCenter
        visible: search.text === ""
        text: I18n.t("Uygulama ara")
        textFormat: Text.PlainText
        color: Theme.tertiary
        font: search.font
        renderType: Text.NativeRendering
      }
    }
  }

  // ---- list
  ListView {
    id: list
    x: 8
    anchors.top: searchBox.bottom
    anchors.topMargin: 8
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 10
    width: parent.width - 16
    clip: true
    spacing: 2
    boundsBehavior: Flickable.StopAtBounds
    model: picker.rows
    reuseItems: true

    Label {
      anchors.centerIn: parent
      visible: list.count === 0
      text: I18n.t("Uygulama bulunamadı")
      color: Theme.secondary
      font.pixelSize: 13
    }

    delegate: Rectangle {
      id: row
      required property var modelData
      required property int index
      readonly property bool chosen: { void picker.island.shortcutConfig; return picker.island.hasShortcut(modelData.item) }
      width: list.width
      height: 42
      radius: 13
      color: rowMouse.pressed ? Theme.fillPressed : rowMouse.containsMouse ? Theme.fillHover : "transparent"
      Behavior on color { ColorAnimation { duration: Theme.ms(110) } }

      Icon {
        id: rowIcon
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        size: 24
        source: row.modelData.image || ""
        name: row.modelData.image ? "" : (row.modelData.icon || "arrow-up-right")
        color: Theme.fg
      }
      Column {
        anchors.left: rowIcon.right
        anchors.leftMargin: 11
        anchors.right: mark.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        Label {
          width: parent.width
          text: row.modelData.label
          font.pixelSize: 13
          strong: row.chosen
        }
        Label {
          width: parent.width
          visible: text !== ""
          text: row.modelData.builtin ? I18n.t("Hazır kısayol") : (row.modelData.sub || "")
          font.pixelSize: 11
          color: Theme.tertiary
        }
      }
      // iOS style: a filled check when it is in the hand, a ring when not.
      Rectangle {
        id: mark
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 22; height: 22; radius: 11
        color: row.chosen ? Theme.blue : "transparent"
        border.width: row.chosen ? 0 : 1.5
        border.color: Theme.ink(Theme.light ? 0.25 : 0.3)
        Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
        scale: row.chosen ? 1 : 0.92
        Behavior on scale {
          enabled: !Theme.reduceMotion
          SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
        }
        Icon {
          anchors.centerIn: parent
          visible: row.chosen
          name: "check"
          size: 13
          color: Theme.onTint
        }
      }
      MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: picker.island.toggleShortcut(row.modelData.item)
      }
      Accessible.role: Accessible.CheckBox
      Accessible.name: row.modelData.label
      Accessible.checked: row.chosen
      Accessible.onPressAction: picker.island.toggleShortcut(row.modelData.item)
    }
  }
}
