import QtQuick
import Quickshell
import "../components"

// Home: a big clock whose digits roll as the minutes turn, the battery in a
// racing face with a segmented capsule, the language flag waving and the
// theme palette, the date in letter-spaced capitals, and the launch
// shortcuts as a hand of playing cards (ShortcutDeck) with a picker to
// choose them (ShortcutPicker). Agent usage lives on the agent page.
Page {
  id: page

  property var island
  implicitHeight: pickerOpen ? Math.max(col.implicitHeight + 8, 420) : col.implicitHeight + 8

  // The shortcut picker covers the page while open (and the page grows to
  // hold its list).
  property bool pickerOpen: false

  // The date tracks in (its letters close up) as the page opens.
  property real dateSpacing: 2
  NumberAnimation {
    id: dateIn
    target: page; property: "dateSpacing"
    from: Theme.reduceMotion ? 2 : 6; to: 2
    duration: Theme.ms(700)
    easing.type: Easing.OutCubic
  }

  // ---- clock: one rolling slot per character. When a digit changes (the
  // minute turns) the old one rolls up and out and the new one rises in on
  // a spring, like an odometer; when the page opens, every digit rolls in,
  // one after another.
  TextMetrics {
    id: digitMetrics
    font.family: Theme.clockFont
    font.pixelSize: page.clockSize
    font.weight: Font.ExtraLight
    font.variableAxes: ({ "wght": 220 })
    text: "0"
  }
  FontMetrics { id: clockFontMetrics; font: digitMetrics.font }
  readonly property int clockSize: 170
  // The digits' ink box: top of a figure to the baseline.
  readonly property real digitTop: clockFontMetrics.ascent + digitMetrics.tightBoundingRect.y
  readonly property real digitH: digitMetrics.tightBoundingRect.height

  component Glyph: Text {
    font: digitMetrics.font
    color: Theme.fg
    textFormat: Text.PlainText
    renderType: Text.QtRendering
  }
  component Roll: Item {
    id: roll
    property string ch: ""
    property int order: 0
    readonly property bool dot: ch === "." || ch === ":"
    // Proportional figures, as drawn: a slot is as wide as its digit and
    // eases to the new width when the digit changes.
    TextMetrics { id: own; font: digitMetrics.font; text: roll.cur }
    width: Math.ceil(own.advanceWidth)
    Behavior on width {
      enabled: !Theme.reduceMotion
      NumberAnimation { duration: Theme.ms(420); easing.type: Easing.OutCubic }
    }
    height: Math.ceil(page.digitH) + 2
    clip: true
    property string cur: ""
    property string prev: ""
    property real p: 1
    onChChanged: {
      prev = cur
      cur = ch
      if (prev !== "" && prev !== cur && !Theme.reduceMotion) { p = 0; rollAnim.restart() } else p = 1
    }
    function replay() {
      if (Theme.reduceMotion || dot) return
      prev = ""
      p = 0
      rollAnim.restart()
    }
    // The separator breathes once a second, as on a digital clock.
    SequentialAnimation on opacity {
      running: roll.dot && page.shown && !Theme.reduceMotion
      loops: Animation.Infinite
      onRunningChanged: if (!running) roll.opacity = 1
      NumberAnimation { to: 0.3; duration: 500; easing.type: Easing.InOutSine }
      NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutSine }
    }
    SequentialAnimation {
      id: rollAnim
      PauseAnimation { duration: roll.order * 55 }
      NumberAnimation { target: roll; property: "p"; from: 0; to: 1; duration: Theme.ms(620); easing.type: Easing.OutBack; easing.overshoot: 0.9 }
    }
    Glyph {
      text: roll.prev
      y: -page.digitTop + 1 - roll.height * roll.p
      opacity: 1 - roll.p
    }
    Glyph {
      text: roll.cur
      y: -page.digitTop + 1 + roll.height * (1 - roll.p)
      opacity: Math.min(1, roll.p * 1.5)
    }
  }

  // The battery level shown counts up from zero when the page opens, as a
  // gauge sweeping to its reading; the segments fill with it.
  property real shownBattery: island.batteryPercent
  NumberAnimation {
    id: batterySweep
    target: page; property: "shownBattery"
    from: 0; to: island.batteryPercent
    duration: Theme.ms(900)
    easing.type: Easing.OutCubic
    onStopped: page.shownBattery = Qt.binding(() => island.batteryPercent)
  }
  function intro() {
    for (var i = 0; i < clockRow.children.length; i++) {
      var c = clockRow.children[i]
      if (c.replay) c.replay()
    }
    if (!Theme.reduceMotion && island.hasBattery) batterySweep.restart()
    dateIn.restart()
  }
  Connections {
    target: page
    function onShownChanged() { if (page.shown) page.intro() }
  }

  Column {
    id: col
    width: parent.width
    spacing: 8

    // ---- glance: the big clock on the left; on the right the battery
    // (level in a racing face, a segmented capsule), and under it the
    // language flag and the theme palette.
    Item {
      id: glance
      width: parent.width
      height: leftCol.height

      // The clock, and the date right under it.
      Column {
        id: leftCol
        spacing: 2
        Row {
          id: clockRow
          x: 2
          readonly property bool twelve: /h/.test(String(island.cfg("clockFormat"))) && !/H/.test(String(island.cfg("clockFormat")))
          readonly property string text: Qt.locale(island.localeName).toString(new Date(island.nowMs), twelve ? "h.mm" : "HH.mm")
          Repeater {
            model: clockRow.text.length
            delegate: Roll {
              required property int index
              ch: clockRow.text.charAt(index)
              order: index
            }
          }
          Accessible.role: Accessible.StaticText
          Accessible.name: clockRow.text
        }
        Item {
          id: dateLine
          width: glance.width - editButton.width - 12
          height: 24
          Text {
            id: dateText
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            readonly property string raw: Qt.locale(island.localeName).toString(new Date(island.nowMs), I18n.t("dddd, d MMMM"))
            // Turkish capitals keep their dots (i → İ).
            text: (I18n.lang === "tr" ? raw.split("i").join("İ") : raw).toUpperCase()
            textFormat: Text.PlainText
            font.family: Theme.font
            font.pixelSize: 13
            font.weight: Font.Medium
            font.letterSpacing: page.dateSpacing
            renderType: Text.NativeRendering
            color: Theme.ink(Theme.light ? 0.82 : 0.86)
          }
        }
      }
      Column {
        id: side
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 0
        // Battery, flag and palette fit beside the figures, above Edit.
        spacing: 4

        Row {
          id: batteryRow
          visible: island.hasBattery
          spacing: 10
          readonly property int pct: Math.round(page.shownBattery)
          readonly property bool low: island.batteryPercent <= 15 && !island.batteryCharging
          // The figure stays in ink; the bars carry the state: green while
          // charging, red when low.
          readonly property color barTone: low ? Theme.red : island.batteryCharging ? Theme.green : Theme.fg

          // The level in a racing face, the sign small beside it (Turkish
          // writes it first: %95).
          Row {
            id: pctRow
            anchors.verticalCenter: parent.verticalCenter
            layoutDirection: I18n.lang === "tr" ? Qt.LeftToRight : Qt.RightToLeft
            spacing: 1
            Text {
              anchors.baseline: pctNum.baseline
              anchors.baselineOffset: -9
              text: "%"
              textFormat: Text.PlainText
              font.family: Theme.raceFont
              font.pixelSize: 17
              color: batteryRow.low ? Theme.red : Theme.secondary
            }
            Text {
              id: pctNum
              text: batteryRow.pct
              textFormat: Text.PlainText
              font.family: Theme.raceFont
              font.pixelSize: 30
              color: batteryRow.low ? Theme.red : Theme.fg
              Behavior on color { ColorAnimation { duration: Theme.ms(300) } }
            }
          }

          // The capsule: three slanted bars filling left to right.
          Rectangle {
            id: capsule
            anchors.verticalCenter: parent.verticalCenter
            width: 66; height: 30
            radius: height / 2
            color: Theme.ink(Theme.light ? 0.04 : 0.05)
            border.width: 1.5
            border.color: Theme.ink(Theme.light ? 0.45 : 0.5)
            readonly property real level: Math.max(0, Math.min(1, page.shownBattery / 100))
            Row {
              anchors.centerIn: parent
              spacing: 4
              Repeater {
                model: 3
                delegate: Item {
                  id: seg
                  required property int index
                  width: 12; height: 18
                  readonly property real fill: Math.max(0, Math.min(1, capsule.level * 3 - index))
                  // Leaned forward, like the bars of a racing gauge (sheared
                  // about their middle, so the row stays centred).
                  transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.3, 0, 2.7, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                  Rectangle {
                    anchors.fill: parent
                    radius: 2
                    color: Theme.ink(Theme.light ? 0.10 : 0.13)
                  }
                  Rectangle {
                    width: parent.width
                    height: parent.height * seg.fill
                    anchors.bottom: parent.bottom
                    radius: 2
                    color: batteryRow.barTone
                    Behavior on color { ColorAnimation { duration: Theme.ms(300) } }
                  }
                  // Charging: a light runs through the bars, one after another.
                  Rectangle {
                    id: runner
                    anchors.fill: parent
                    radius: 2
                    color: "#ffffff"
                    opacity: 0
                    SequentialAnimation {
                      running: island.batteryCharging && page.shown && !Theme.reduceMotion
                      loops: Animation.Infinite
                      onRunningChanged: if (!running) runner.opacity = 0
                      PauseAnimation { duration: seg.index * 200 }
                      NumberAnimation { target: runner; property: "opacity"; to: 0.5; duration: 240; easing.type: Easing.OutQuad }
                      NumberAnimation { target: runner; property: "opacity"; to: 0; duration: 480; easing.type: Easing.InQuad }
                      PauseAnimation { duration: (2 - seg.index) * 200 + 600 }
                    }
                  }
                  // Low: the last bar blinks.
                  SequentialAnimation on opacity {
                    running: batteryRow.low && seg.index === 0 && page.shown && !Theme.reduceMotion
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) seg.opacity = 1
                    NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                  }
                }
              }
            }
          }
          Accessible.role: Accessible.ProgressBar
          Accessible.name: I18n.t("Pil") + " " + Math.round(island.batteryPercent) + "%"
        }

        // Flag and palette, one above the other, centred under the capsule.
        Item {
          width: batteryRow.visible ? batteryRow.width : buttons.width
          height: buttons.height

          // Under the battery figure: which screen the island lives on (the
          // others get a mini island). Only with more than one screen.
          Rectangle {
            id: screenButton
            visible: page.multiScreen
            readonly property real anchorRight: batteryRow.visible ? pctRow.x + pctRow.width : -8
            x: Math.round(anchorRight - width)
            y: 3
            width: screenRow.implicitWidth + 16
            height: 24
            radius: height / 2
            color: screenMouse.pressed ? Theme.fillPressed : screenMouse.containsMouse || page.screenOpen ? Theme.fill : "transparent"
            border.width: 1.25
            border.color: Theme.ink(screenMouse.containsMouse || page.screenOpen ? 0.5 : 0.3)
            Behavior on color { ColorAnimation { duration: Theme.ms(120) } }
            Behavior on border.color { ColorAnimation { duration: Theme.ms(120) } }
            scale: screenMouse.pressed ? 0.94 : 1
            Behavior on scale {
              enabled: !Theme.reduceMotion
              SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
            }
            Row {
              id: screenRow
              anchors.centerIn: parent
              spacing: 5
              Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: page.pinnedScreen ? "monitor" : "sparkles"
                size: 13
                color: Theme.fg
              }
              Label {
                anchors.verticalCenter: parent.verticalCenter
                text: page.pinnedScreen ? page.screenShort(page.pinnedScreen) : I18n.t("Oto")
                font.pixelSize: 11
                strong: true
              }
            }
            MouseArea {
              id: screenMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: { page.langOpen = false; page.themeOpen = false; page.screenOpen = !page.screenOpen }
            }
            Accessible.role: Accessible.ComboBox
            Accessible.name: I18n.t("Ana ada ekranı") + ": " + (page.pinnedScreen ? page.screenLabel(page.pinnedScreen) : I18n.t("Otomatik"))
            Accessible.onPressAction: page.screenOpen = !page.screenOpen
          }

          Column {
            id: buttons
            // The capsule is the row's last item: its centre is half its
            // width in from the right.
            x: batteryRow.visible ? Math.round(parent.width - capsule.width / 2 - width / 2) : 0
            spacing: 2

            Item {
              id: langButton
              width: waving.width; height: waving.height
              anchors.horizontalCenter: parent.horizontalCenter
              scale: langMouse.pressed ? 0.92 : langMouse.containsMouse ? 1.08 : 1
              Behavior on scale {
                enabled: !Theme.reduceMotion
                SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
              }
              WavingFlag {
                id: waving
                code: I18n.lang
                flagWidth: 33
                running: page.shown
                gust: langMouse.containsMouse ? 1 : 0
              }
              MouseArea {
                id: langMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { page.themeOpen = false; page.screenOpen = false; page.langOpen = !page.langOpen }
              }
              Accessible.role: Accessible.ComboBox
              Accessible.name: I18n.t("Dil") + ": " + (I18n.languages.find(l => l.code === I18n.lang) || {}).name
              Accessible.onPressAction: page.langOpen = !page.langOpen
            }

            Item {
              id: themeButton
              width: 28; height: 28
              anchors.horizontalCenter: parent.horizontalCenter
              Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: themeMouse.containsMouse || page.themeOpen ? Theme.fill : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.ms(120) } }
              }
              Icon {
                anchors.centerIn: parent
                name: "palette-classic"
                size: 22
                color: Theme.fg
                rotation: themeMouse.containsMouse || page.themeOpen ? -18 : 0
                Behavior on rotation {
                  enabled: !Theme.reduceMotion
                  SpringAnimation { spring: 4; damping: 0.35; epsilon: 0.1 }
                }
                scale: themeMouse.pressed ? 0.9 : 1
                Behavior on scale {
                  enabled: !Theme.reduceMotion
                  SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
                }
              }
              MouseArea {
                id: themeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { page.langOpen = false; page.screenOpen = false; page.themeOpen = !page.themeOpen }
              }
              Accessible.role: Accessible.ComboBox
              Accessible.name: I18n.t("Tema") + ": " + (island.lightMode ? I18n.tc("Açık|appearance") : I18n.t("Koyu")) + (island.glassOn ? ", Liquid Glass" : "")
              Accessible.onPressAction: page.themeOpen = !page.themeOpen
            }
          }
        }
      }
      // Edit: on the date line, under the palette.
      Rectangle {
        id: editButton
        anchors.right: parent.right
        y: leftCol.y + dateLine.y + Math.round((dateLine.height - height) / 2)
        width: editLabel.implicitWidth + 30
        height: 30
        radius: height / 2
        color: editMouse.pressed ? Theme.fillPressed : editMouse.containsMouse ? Theme.fill : "transparent"
        border.width: 1.5
        border.color: Theme.ink(editMouse.containsMouse ? 0.55 : 0.35)
        Behavior on color { ColorAnimation { duration: Theme.ms(120) } }
        Behavior on border.color { ColorAnimation { duration: Theme.ms(120) } }
        scale: editMouse.pressed ? 0.95 : 1
        Behavior on scale {
          enabled: !Theme.reduceMotion
          SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
        }
        Label {
          id: editLabel
          anchors.centerIn: parent
          text: I18n.t("Düzenle")
          font.pixelSize: 13
          strong: true
        }
        MouseArea {
          id: editMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: page.pickerOpen = true
        }
        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Kısayolları düzenle")
        Accessible.onPressAction: page.pickerOpen = true
      }
    }

    // ---- the bar's center is under the island: offer to make room
    Rectangle {
      visible: island.barHint
      width: parent.width
      height: 52
      radius: 18
      color: Theme.fill
GlassSheen {}
      Icon {
        id: barIcon
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        name: "sparkles"
        size: 18
        color: Theme.secondary
      }
      Column {
        anchors.left: barIcon.right
        anchors.leftMargin: 12
        anchors.right: barButtons.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Label {
          width: parent.width
          text: island.onIslandsBar ? I18n.t("Bar'ın ortası dolu") : I18n.t("Önerilen: Islands bar")
          font.pixelSize: 13
          strong: true
        }
        Label {
          width: parent.width
          text: island.onIslandsBar ? I18n.t("Öğeler sağa taşınır, geri alınabilir") : I18n.t("Ada onunla tasarlandı, geri alınabilir")
          font.pixelSize: 12
          color: Theme.secondary
        }
      }
      Row {
        id: barButtons
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        IslandButton {
          size: 34
          text: island.onIslandsBar ? I18n.t("Yer aç") : I18n.t("Kur")
          fontSize: 13
          prominent: true
          tint: Theme.blue
          accessibleName: island.onIslandsBar ? I18n.t("Bar'ın ortasındaki öğeleri sağa taşı") : I18n.t("Islands bar'ı kur ve bar'ın ortasını boşalt")
          onClicked: island.makeRoomInBar()
        }
        IslandButton {
          size: 34
          icon: "x"
          iconSize: 14
          filled: false
          tint: Theme.secondary
          accessibleName: I18n.t("Bir daha gösterme")
          onClicked: island.setConfig("barHintDismissed", true)
        }
      }
    }

    // ---- screen recording in progress
    Rectangle {
      visible: island.recording.active
      width: parent.width
      height: 46
      radius: 23
      color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.14)
      Row {
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: 12; height: 12; radius: 6
          color: Theme.red
        }
        Label {
          anchors.verticalCenter: parent.verticalCenter
          text: I18n.t("Ekran kaydı %1").arg(island.timer.format(island.nowMs - island.recording.startedAt, false))
          font.pixelSize: 14
          strong: true
          tabular: true
          color: Theme.red
        }
      }
      IslandButton {
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        size: 34
        text: I18n.t("Durdur")
        prominent: true
        tint: Theme.red
        accessibleName: I18n.t("Ekran kaydını durdur")
        onClicked: { island.recording.stop(); island.collapse() }
      }
    }

    // ---- shortcuts: a hand of cards (pages/ShortcutDeck.qml); wheel or
    // drag turns it, Edit opens the picker.
    ShortcutDeck {
      id: deck
      width: parent.width
      height: implicitHeight
      island: page.island
      shown: page.shown
    }
  }

  // The click-away overlays sit above the theme / language buttons. A click that
  // lands on the other button switches popovers in one click.
  function overButton(item, mouse, overlay) {
    var p = overlay.mapToItem(item, mouse.x, mouse.y)
    return p.x >= 0 && p.y >= 0 && p.x <= item.width && p.y <= item.height
  }
  // A popover sits left of the button column, its arrow on the button.
  function buttonCenterY(item) { void page.langOpen; void page.themeOpen; void page.screenOpen; return item.mapToItem(page, 0, item.height / 2).y }
  function popoverRight() { void page.langOpen; void page.themeOpen; void page.screenOpen; return side.mapToItem(page, 0, 0).x - 12 }

  property bool langOpen: false
  property bool themeOpen: false
  property bool screenOpen: false
  onShownChanged: if (!shown) { langOpen = false; themeOpen = false; screenOpen = false; pickerOpen = false }

  // ---- screens: where the island lives ("screen" in the config; empty:
  // it follows the pointer)
  readonly property bool multiScreen: Quickshell.screens.length > 1
  readonly property var pinnedScreen: {
    var want = String(island.cfg("screen") || ""), all = Quickshell.screens
    if (want === "") return null
    for (var i = 0; i < all.length; i++) if (all[i].name === want) return all[i]
    return null
  }
  function builtIn(s) { return /^(eDP|LVDS|DSI)/i.test(s.name) }
  function screenShort(s) { return builtIn(s) ? I18n.t("Dahili") : s.name.split("-")[0] }
  function screenLabel(s) { return builtIn(s) ? I18n.t("Dahili ekran") : (s.model && String(s.model) !== "" ? String(s.model) : s.name) }
  readonly property var screenChoices: {
    var out = [{ name: "", title: I18n.t("Otomatik"), sub: I18n.t("İmleçle birlikte gezer"), icon: "sparkles" }]
    var all = Quickshell.screens
    for (var i = 0; i < all.length; i++)
      out.push({ name: all[i].name, title: screenLabel(all[i]), sub: Math.round(all[i].width) + "×" + Math.round(all[i].height) + " · " + all[i].name, icon: "monitor" })
    return out
  }

  MouseArea {
    id: away
    anchors.fill: parent
    visible: page.langOpen || page.themeOpen || page.screenOpen
    z: 9
    onClicked: mouse => {
      var toTheme = !page.themeOpen && page.overButton(themeButton, mouse, away)
      var toLang = !page.langOpen && page.overButton(langButton, mouse, away)
      var toScreen = !page.screenOpen && screenButton.visible && page.overButton(screenButton, mouse, away)
      page.langOpen = toLang
      page.themeOpen = toTheme
      page.screenOpen = toScreen
    }
    onWheel: wheel => wheel.accepted = true
  }

  // ---- language
  Popover {
    id: langPop
    z: 10
    open: page.langOpen
    title: I18n.t("Dil")
    readonly property real at: page.buttonCenterY(langButton)
    x: page.popoverRight() - width
    y: Math.max(0, Math.min(page.height - height, at - 30))
    arrowY: at - y

    Column {
      width: parent.width
      spacing: 2
      Repeater {
        model: I18n.languages
        delegate: Rectangle {
          id: langRow
          required property var modelData
          readonly property bool current: modelData.code === I18n.lang
          width: parent.width
          height: 40
          radius: 12
          color: rowMouse.pressed ? Theme.fillPressed : rowMouse.containsMouse ? Theme.fillHover : current ? Theme.fill : "transparent"
          Behavior on color { ColorAnimation { duration: Theme.ms(110) } }
          Flag {
            id: rowFlag
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            code: langRow.modelData.code
            size: 22
          }
          Label {
            anchors.left: rowFlag.right
            anchors.leftMargin: 12
            anchors.right: rowCheck.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: langRow.modelData.name
            font.pixelSize: 13
            strong: langRow.current
          }
          Icon {
            id: rowCheck
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: 15
            color: Theme.blue
            opacity: langRow.current ? 1 : 0
            scale: langRow.current ? 1 : 0.5
            Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
            Behavior on scale {
              enabled: !Theme.reduceMotion
              SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
            }
          }
          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { island.setConfig("language", langRow.modelData.code); page.langOpen = false }
          }
          Accessible.role: Accessible.RadioButton
          Accessible.name: langRow.modelData.name
          Accessible.checked: langRow.current
        }
      }
    }
  }

  // ---- the island's screen
  Popover {
    id: screenPop
    z: 10
    open: page.screenOpen
    width: 250
    title: I18n.t("Ana ada ekranı")
    readonly property real at: page.buttonCenterY(screenButton)
    x: page.popoverRight() - width
    y: Math.max(0, Math.min(page.height - height, at - 30))
    arrowY: at - y

    Column {
      width: parent.width
      spacing: 2
      Repeater {
        model: page.screenChoices
        delegate: Rectangle {
          id: screenRowItem
          required property var modelData
          required property int index
          readonly property bool current: (page.pinnedScreen ? page.pinnedScreen.name : "") === modelData.name
          // The screen the island is on right now (with Automatic, the
          // one under the pointer).
          readonly property bool here: modelData.name !== "" && island.screenName === modelData.name
          width: parent.width
          height: 46
          radius: 12
          color: rowArea.pressed ? Theme.fillPressed : rowArea.containsMouse ? Theme.fillHover : current ? Theme.fill : "transparent"
          Behavior on color { ColorAnimation { duration: Theme.ms(110) } }
          Rectangle {
            id: rowIcon
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30; radius: 9
            color: Theme.ink(Theme.light ? 0.07 : 0.1)
            Icon {
              anchors.centerIn: parent
              name: screenRowItem.modelData.icon
              size: 17
              color: screenRowItem.current ? Theme.blue : Theme.fg
            }
            // A dot on the screen the island is on now.
            Rectangle {
              visible: screenRowItem.here
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: -2
              width: 9; height: 9; radius: 4.5
              color: Theme.green
              border.width: 1.5
              border.color: Qt.tint(Theme.bg, Theme.fill)
            }
          }
          Column {
            anchors.left: rowIcon.right
            anchors.leftMargin: 10
            anchors.right: rowCheck.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Label {
              width: parent.width
              text: screenRowItem.modelData.title
              font.pixelSize: 13
              strong: screenRowItem.current
            }
            Label {
              width: parent.width
              text: screenRowItem.modelData.sub
              font.pixelSize: 10
              color: Theme.secondary
            }
          }
          Icon {
            id: rowCheck
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: 15
            color: Theme.blue
            opacity: screenRowItem.current ? 1 : 0
            scale: screenRowItem.current ? 1 : 0.5
            Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
            Behavior on scale {
              enabled: !Theme.reduceMotion
              SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
            }
          }
          MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { island.setConfig("screen", screenRowItem.modelData.name); page.screenOpen = false }
          }
          Accessible.role: Accessible.RadioButton
          Accessible.name: screenRowItem.modelData.title
          Accessible.checked: screenRowItem.current
        }
      }
    }
  }

  // ---- appearance
  Popover {
    id: themePop
    z: 10
    open: page.themeOpen
    title: I18n.t("Görünüm")
    readonly property real at: page.buttonCenterY(themeButton)
    x: page.popoverRight() - width
    y: Math.max(0, Math.min(page.height - height, at - 30))
    arrowY: at - y

    Column {
      width: parent.width
      spacing: 10

      // Dark and light as two little previews of the island, side by side.
      Row {
        x: 4
        spacing: 8
        Repeater {
          model: [
            { mode: "dark", name: I18n.t("Koyu") },
            { mode: "light", name: I18n.tc("Açık|appearance") }
          ]
          delegate: Item {
            id: tile
            required property var modelData
            readonly property bool light: modelData.mode === "light"
            readonly property bool current: light === island.lightMode
            width: (themePop.width - 16 - 8 - 8) / 2
            height: preview.height + 26
            scale: tileMouse.pressed ? 0.96 : 1
            Behavior on scale {
              enabled: !Theme.reduceMotion
              SpringAnimation { spring: Theme.snapSpring; damping: Theme.snapDamping; epsilon: 0.002 }
            }
            Rectangle {
              id: preview
              width: parent.width
              height: 58
              radius: 14
              color: tile.light ? "#f2f2f7" : "#1c1c1e"
              border.width: tile.current ? 2 : 1
              border.color: tile.current ? Theme.blue : Theme.edge
              Behavior on border.color { ColorAnimation { duration: Theme.ms(140) } }
              // A tiny open island: its pill and two lines of content.
              Rectangle {
                anchors.centerIn: parent
                width: parent.width - 22
                height: parent.height - 18
                radius: 10
                color: tile.light ? "#ffffff" : "#000000"
                border.width: 1
                border.color: tile.light ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.12)
                Column {
                  anchors.verticalCenter: parent.verticalCenter
                  x: 8
                  spacing: 5
                  Rectangle { width: 30; height: 5; radius: 2.5; color: tile.light ? "#1d1d1f" : "#ffffff" }
                  Rectangle { width: 46; height: 4; radius: 2; color: tile.light ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(1, 1, 1, 0.3) }
                }
              }
            }
            Label {
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom
              text: tile.modelData.name
              font.pixelSize: 12
              strong: tile.current
              color: tile.current ? Theme.fg : Theme.secondary
            }
            MouseArea {
              id: tileMouse
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: island.setConfig("appearance", tile.modelData.mode)
            }
            Accessible.role: Accessible.RadioButton
            Accessible.name: tile.modelData.name
            Accessible.checked: tile.current
          }
        }
      }

      Rectangle { x: 8; width: parent.width - 16; height: 1; color: Theme.hairline }

      // Liquid Glass: on or off, in either appearance.
      Rectangle {
        width: parent.width
        height: 40
        radius: 12
        color: glassMouse.containsMouse ? Theme.fillHover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.ms(110) } }
        Icon {
          id: glassIcon
          x: 10
          anchors.verticalCenter: parent.verticalCenter
          name: "droplet"
          size: 18
          color: Theme.fg
        }
        Label {
          anchors.left: glassIcon.right
          anchors.leftMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          text: "Liquid Glass"
          font.pixelSize: 13
          strong: island.glassOn
        }
        // Switch, iOS style.
        Rectangle {
          anchors.right: parent.right
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          width: 40; height: 24; radius: 12
          color: island.glassOn ? Theme.green : Theme.ink(Theme.light ? 0.16 : 0.22)
          Behavior on color { ColorAnimation { duration: Theme.ms(160) } }
          Rectangle {
            width: 20; height: 20; radius: 10
            y: 2
            x: island.glassOn ? parent.width - width - 2 : 2
            color: "#ffffff"
            Behavior on x {
              enabled: !Theme.reduceMotion
              SpringAnimation { spring: 6; damping: 0.55; epsilon: 0.2 }
            }
          }
        }
        MouseArea {
          id: glassMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: island.setConfig("glass", !island.glassOn)
        }
        Accessible.role: Accessible.CheckBox
        Accessible.name: "Liquid Glass"
        Accessible.checked: island.glassOn
        Accessible.onPressAction: island.setConfig("glass", !island.glassOn)
      }
    }
  }

  ShortcutPicker {
    z: 20
    anchors.fill: parent
    island: page.island
    open: page.pickerOpen
    onCloseRequested: page.pickerOpen = false
  }
}
