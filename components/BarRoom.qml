pragma Singleton
import QtQuick

// How much of the bar the island takes up right now, shared by the island
// (a service) and its bar widget (BarGap.qml), which live in the same engine.
QtObject {
  property real extent: 0      // px the island covers, centred, side bubbles included
  property string screen: ""   // the monitor it is on
}
