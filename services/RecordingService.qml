import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording started by Omarchy (gpu-screen-recorder), shown as the
// red recording activity iPhone users know. Stopping goes through Omarchy's
// own script so the file is finalized and its notification fires.
Item {
  id: rec

  property bool active: false
  property double startedAt: 0

  function stop() {
    Quickshell.execDetached(["omarchy-capture-screenrecording", "--stop-recording"])
  }

  // comm is cut to 15 characters by the kernel, so `-x` needs the short name
  // (cheap: no scan of every cmdline, unlike `-f`).
  property bool probed: false
  Process {
    id: probe
    command: ["pgrep", "-x", "gpu-screen-reco"]
    onExited: (code, status) => {
      var now = code === 0
      if (now && !rec.active) {
        rec.startedAt = Date.now()
        // First probe of this shell session already finds a recording: it
        // started before us, so ask for its real age.
        if (!rec.probed) age.running = true
      }
      rec.active = now
      rec.probed = true
    }
  }

  Process {
    id: age
    command: ["sh", "-c", "ps -o etimes= -p \"$(pgrep -xo gpu-screen-reco)\" 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var secs = parseInt(text.trim())
        if (rec.active && secs >= 0 && secs < 86400) rec.startedAt = Date.now() - secs * 1000
      }
    }
  }

  Timer {
    interval: 3000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: if (!probe.running) probe.running = true
  }
}
