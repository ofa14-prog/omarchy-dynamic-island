import QtQuick
import "../components"

// Month calendar: the island already shows the date, so a glance at the
// month needs no separate calendar widget in the bar.
// Wheel over the island changes tabs, so months move with the arrows; a
// click on the title goes back to today.
Page {
  id: page

  property var island
  readonly property var loc: Qt.locale(island.localeName)
  readonly property date today: new Date(island.nowMs)

  // First day of the month on screen.
  property int viewYear: today.getFullYear()
  property int viewMonth: today.getMonth()
  readonly property int firstDow: loc.firstDayOfWeek % 7   // Qt: 1=Mon … 7=Sun → 0=Sun

  onShownChanged: if (shown) { viewYear = today.getFullYear(); viewMonth = today.getMonth() }

  function step(delta) {
    var d = new Date(viewYear, viewMonth + delta, 1)
    viewYear = d.getFullYear(); viewMonth = d.getMonth()
  }

  readonly property var cells: {
    var first = new Date(viewYear, viewMonth, 1)
    var lead = (first.getDay() - firstDow + 7) % 7
    var start = new Date(viewYear, viewMonth, 1 - lead)
    var out = []
    for (var i = 0; i < 42; i++) {
      var d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
      out.push({ day: d.getDate(), inMonth: d.getMonth() === viewMonth,
                 isToday: d.toDateString() === today.toDateString(),
                 weekend: d.getDay() === 0 || d.getDay() === 6 })
    }
    // Drop a trailing all-next-month week.
    if (!out[35].inMonth) out = out.slice(0, 35)
    return out
  }

  readonly property int rows: cells.length / 7
  readonly property int cell: 30
  implicitHeight: 40 + 22 + rows * cell + 6

  // ---------------------------------------------------------------- header
  Item {
    id: header
    width: parent.width
    height: 40

    Label {
      id: title
      anchors.left: parent.left
      anchors.leftMargin: 6
      anchors.verticalCenter: parent.verticalCenter
      text: {
        var s = page.loc.standaloneMonthName(page.viewMonth, Locale.LongFormat)
        return s.charAt(0).toUpperCase() + s.slice(1) + "  " + page.viewYear
      }
      font.pixelSize: 18
      strong: true
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: { page.viewYear = page.today.getFullYear(); page.viewMonth = page.today.getMonth() }
      }
    }

    Label {
      anchors.left: title.right
      anchors.leftMargin: 12
      anchors.verticalCenter: parent.verticalCenter
      text: page.loc.toString(page.today, "dddd d")
      font.pixelSize: 13
      color: Theme.secondary
    }

    Row {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 6
      IslandButton {
        size: 32
        icon: "chevron-up"
        rotation: -90
        accessibleName: I18n.t("Önceki ay")
        onClicked: page.step(-1)
      }
      IslandButton {
        size: 32
        icon: "chevron-up"
        rotation: 90
        accessibleName: I18n.t("Sonraki ay")
        onClicked: page.step(1)
      }
    }
  }

  // ---------------------------------------------------------------- weekdays
  Row {
    id: weekdays
    anchors.top: header.bottom
    width: parent.width
    height: 22
    Repeater {
      model: 7
      delegate: Label {
        required property int index
        width: weekdays.width / 7
        height: weekdays.height
        horizontalAlignment: Text.AlignHCenter
        text: page.loc.standaloneDayName((page.firstDow + index) % 7, Locale.NarrowFormat).toUpperCase()
        font.pixelSize: 11
        strong: true
        color: Theme.tertiary
      }
    }
  }

  // ---------------------------------------------------------------- grid
  Grid {
    id: grid
    anchors.top: weekdays.bottom
    width: parent.width
    columns: 7
    Repeater {
      model: page.cells
      delegate: Item {
        required property var modelData
        width: grid.width / 7
        height: page.cell
        Rectangle {
          anchors.centerIn: parent
          width: 26; height: 26
          radius: 13
          color: modelData.isToday ? Theme.red : "transparent"
        }
        Label {
          anchors.centerIn: parent
          text: modelData.day
          tabular: true
          font.pixelSize: 13
          strong: modelData.isToday
          color: modelData.isToday ? "#ffffff"
               : !modelData.inMonth ? Theme.tertiary
               : modelData.weekend ? Theme.secondary : Theme.fg
          opacity: modelData.inMonth ? 1 : 0.6
        }
      }
    }
  }
}
