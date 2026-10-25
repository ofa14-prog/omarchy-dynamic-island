import QtQuick
import Quickshell.Io

// Mouse-wheel volume: wheel angle accumulates to 120 per 5 % step (touchpads
// send dozens of tiny events), horizontal scroll is ignored, and at most one
// omarchy-audio-output-volume process runs at a time; steps that arrive
// meanwhile are coalesced into the next call.
QtObject {
  id: root

  property real acc: 0
  property int pending: 0          // percent still to apply

  // Returns true when the event was used.
  function feed(wheel) {
    if (wheel.angleDelta.y === 0) { wheel.accepted = false; return false }
    acc += wheel.angleDelta.y
    var steps = Math.trunc(acc / 120)
    if (steps !== 0) {
      acc -= steps * 120
      pending = Math.max(-30, Math.min(30, pending + steps * 5))
      flush()
    }
    return true
  }

  function flush() {
    if (proc.running || pending === 0) return
    proc.command = ["omarchy-audio-output-volume", (pending > 0 ? "+" : "") + pending]
    pending = 0
    proc.running = true
  }

  property Process proc: Process {
    onRunningChanged: if (!running) root.flush()
  }
}
