import QtQuick
import Quickshell
import qs.Commons
import qs.Ui
import "components"

// Optional bar widget: an empty space as wide as the island.
//
// The island floats over the middle of the bar, so whatever the bar shows
// there is covered when the island grows. With this in the bar's `center`
// section, Omarchy keeps the space centred under the island and the widgets
// in `centerBegin` and `centerEnd` sit against its edges: they slide out
// with the island's own spring, and back when it shrinks.
//
// It takes no room anywhere it would not line up with the island: in another
// section, on a bar that is not at the top, on a monitor without the island.
BarWidget {
  id: root
  moduleName: "io.github.ofa14-prog.dynamic-island"

  readonly property var surface: QsWindow.window
  readonly property bool lined: fixedEdge === "center" && !vertical
    && (!bar || bar.position === undefined || bar.position === "top")
    && BarRoom.extent > 0 && !!surface && !!surface.screen && surface.screen.name === BarRoom.screen

  implicitWidth: lined ? Math.round(BarRoom.extent + Style.space(8) * 2) : 0
  implicitHeight: lined ? Style.space(20) : 0
}
