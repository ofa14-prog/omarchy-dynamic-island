import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

// Connections coming and going: Bluetooth devices (with their battery when
// they report one) and networks (Wi-Fi, Ethernet, VPN), for the island's
// banner. Off (`enabled: false`), it listens to nothing and runs nothing.
//
// Networks come from NetworkManager, Omarchy's default: `nmcli monitor`
// waits for events, so there is no polling. Without nmcli only Bluetooth
// is reported.
Item {
  id: service

  // kind: headphones | keyboard | mouse | phone | bluetooth | wifi | ethernet | vpn
  // battery: 0–100, or -1 when unknown
  signal changed(string kind, string name, bool connected, int battery)

  // The shell starting up (or this being switched on) finds everything that
  // is already connected; that is not news.
  property bool ready: false
  onEnabledChanged: { ready = false; networks = null }
  Timer { running: service.enabled && !service.ready; interval: 6000; onTriggered: service.ready = true }

  function report(kind, name, connected, battery) {
    if (enabled && ready) changed(kind, String(name || "").slice(0, 48), connected, battery)
  }

  // ------------------------------------------------------------ bluetooth

  function deviceKind(device) {
    var icon = String(device.icon || "")
    if (/audio|headset|headphone/.test(icon)) return "headphones"
    if (/keyboard/.test(icon)) return "keyboard"
    if (/mouse/.test(icon)) return "mouse"
    if (/phone/.test(icon)) return "phone"
    return "bluetooth"
  }

  Instantiator {
    model: service.enabled ? Bluetooth.devices : null
    delegate: QtObject {
      id: entry
      required property var modelData
      readonly property bool linked: modelData.connected
      onLinkedChanged: {
        settle.stop()
        if (linked) settle.start()
        else service.report(service.deviceKind(modelData), modelData.name || modelData.deviceName, false, -1)
      }
      // The battery level usually arrives a moment after the link.
      readonly property Timer settle: Timer {
        interval: 1200
        onTriggered: {
          var d = entry.modelData
          if (d && d.connected)
            service.report(service.deviceKind(d), d.name || d.deviceName, true, d.batteryAvailable ? Math.round(d.battery * 100) : -1)
        }
      }
    }
  }

  // ------------------------------------------------------------ networks

  property var networks: null    // "kind:name" → { kind, name }; null before the first read

  Process {
    running: service.enabled
    command: ["nmcli", "monitor"]
    stdout: SplitParser { onRead: networkSettle.restart() }
  }
  // One change is a burst of events: read the result once they stop.
  Timer { id: networkSettle; interval: 1200; onTriggered: if (service.enabled) networkQuery.running = true }
  Process {
    id: networkQuery
    running: service.enabled
    command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show", "--active"]
    stdout: StdioCollector { onStreamFinished: if (service.enabled) service.readNetworks(text) }
  }

  function readNetworks(output) {
    var next = {}
    var kinds = { "802-11-wireless": "wifi", "802-3-ethernet": "ethernet", "vpn": "vpn", "wireguard": "vpn" }
    output.split("\n").slice(0, 64).forEach(line => {
      // NAME:TYPE, with ":" and "\" in names escaped.
      var m = /^((?:\\.|[^:\\])*):(.*)$/.exec(line)
      var kind = m ? kinds[m[2]] : ""
      if (!kind) return
      var name = m[1].replace(/\\(.)/g, "$1")
      next[kind + ":" + name] = { kind: kind, name: name }
    })
    var before = networks
    networks = next
    if (!before) return
    var now = Object.keys(next)
    now.forEach(k => { if (!before[k]) report(next[k].kind, next[k].name, true, -1) })
    Object.keys(before).forEach(k => {
      if (next[k]) return
      // Moving to another Wi-Fi only announces the new one.
      if (before[k].kind === "wifi" && now.some(n => next[n].kind === "wifi")) return
      report(before[k].kind, before[k].name, false, -1)
    })
  }
}
