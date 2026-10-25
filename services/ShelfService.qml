import QtQuick
import Quickshell
import Quickshell.Io

// The file shelf: drop files on the island to park them, drag them back out
// into any app later. Stores references (paths), never copies, and survives
// restarts.
Item {
  id: shelf

  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/dynamic-island"
  readonly property string storePath: stateDir + "/shelf.json"
  property var items: []           // [{ path, name, ext, isImage, added }] (persisted; set via setItems)
  // The same entries as a ListModel, kept in step incrementally so the page's
  // add/remove/displaced transitions run and its scroll position survives.
  readonly property var model: listModel
  ListModel { id: listModel }
  readonly property int count: items.length
  readonly property int limit: 24

  // Images and text pasted onto the shelf are saved here, named by content
  // so the same clip is never stored twice. They go when they leave the shelf.
  readonly property string clipDir: stateDir + "/clips"
  readonly property real fullness: Math.min(1, count / limit)

  readonly property var imageExt: ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif", "heic"]

  // file:// URLs are percent-decoded; anything else is already a raw path
  // (a file may legitimately be called "50%25.txt").
  function decode(url) {
    var s = String(url)
    if (s.indexOf("file://") !== 0) return s
    s = s.substring(7)
    if (s.indexOf("localhost/") === 0) s = s.substring(9)
    try { s = decodeURIComponent(s) } catch (e) {}
    return s
  }

  // Path -> file:// URL, escaping every segment (#, ? and % included).
  function fileUrl(path) {
    return "file://" + String(path).split("/").map(encodeURIComponent).join("/")
  }

  // Replace the entries and bring the ListModel to match with the fewest
  // changes: removals, moves to the front, insertions.
  function setItems(next) {
    items = next
    var keep = {}
    for (var i = 0; i < next.length; i++) keep[next[i].path] = true
    for (var r = listModel.count - 1; r >= 0; r--)
      if (!keep[listModel.get(r).path]) listModel.remove(r)
    for (var j = 0; j < next.length; j++) {
      if (j < listModel.count && listModel.get(j).path === next[j].path) continue
      var from = -1
      for (var k = j + 1; k < listModel.count; k++)
        if (listModel.get(k).path === next[j].path) { from = k; break }
      if (from !== -1) listModel.move(from, j, 1)
      else listModel.insert(j, next[j])
    }
  }

  // Emitted with how many of the oldest entries made room for new ones.
  signal evicted(int n)

  function entryFor(path) {
    var clean = path.replace(/\/+$/, "")
    var name = clean.substring(clean.lastIndexOf("/") + 1) || clean
    var dot = name.lastIndexOf(".")
    var ext = dot > 0 ? name.substring(dot + 1).toLowerCase() : ""
    return { path: clean, name: name, ext: ext, isImage: imageExt.indexOf(ext) !== -1, added: Date.now() }
  }

  function addUrls(urls) {
    var next = items.slice()
    var added = 0
    for (var i = 0; i < urls.length; i++) {
      var path = decode(urls[i])
      if (!path || path[0] !== "/") continue
      next = next.filter(it => it.path !== path)
      next.unshift(entryFor(path))
      added++
    }
    if (!added) return 0
    var gone = next.slice(limit)
    setItems(next.slice(0, limit))
    save()
    if (gone.length) {
      dropClips(gone.map(it => it.path))
      evicted(gone.length)
    }
    return added
  }

  function remove(path) {
    setItems(items.filter(it => it.path !== path))
    save()
    dropClips([path])
  }

  function clear() {
    var paths = items.map(it => it.path)
    setItems([])
    save()
    dropClips(paths)
  }

  function dropClips(paths) {
    // Only files the shelf itself saved: directly in clipDir, no "..".
    var mine = paths.filter(p => p.indexOf(clipDir + "/") === 0
      && p.substring(clipDir.length + 1).indexOf("/") === -1 && p.indexOf("..") === -1)
    if (mine.length) Quickshell.execDetached(["rm", "-f", "--"].concat(mine))
  }

  // ---- add what is on the clipboard
  // Copied files (Files, any file manager: text/uri-list) go on as they are;
  // a copied image or text is saved as a file first. `pasted(added, what)`
  // reports the outcome: what = "files" | "image" | "text" | "known" | "empty".
  signal pasted(int added, string what)

  function addFromClipboard() {
    if (clipboard.running) return
    clipboard.running = true
  }

  Process {
    id: clipboard
    command: ["sh", "-c", `
      dir="$1"
      # Every wl-paste is time-boxed: a stuck clipboard owner must not hang this.
      types=$(timeout 3 wl-paste --list-types 2>/dev/null) || { echo empty; exit 0; }
      has() { printf '%s\n' "$types" | grep -qx "$1"; }
      # Bounded: at most 64 KiB of the list and the shelf's 24 entries.
      if has text/uri-list; then
        echo files; timeout 5 wl-paste -n -t text/uri-list | head -c 65536 | tr -d '\r' | grep '^file://' | head -n 24; exit 0
      fi
      if has x-special/gnome-copied-files; then
        echo files; timeout 5 wl-paste -n -t x-special/gnome-copied-files | head -c 65536 | grep '^file://' | head -n 24; exit 0
      fi
      mkdir -p "$dir"
      # A private temp file per run (never a fixed, symlinkable name).
      tmp=$(mktemp "$dir/.paste.XXXXXX") || exit 0
      trap 'rm -f "$tmp"' EXIT
      img=$(printf '%s\n' "$types" | grep -m1 '^image/')
      if [ -n "$img" ]; then
        ext=\${img#image/}; ext=\${ext%%+*}; [ "$ext" = jpeg ] && ext=jpg
        # Up to 50 MiB; anything bigger is dropped rather than half-saved.
        timeout 5 wl-paste -t "$img" | head -c 52428801 > "$tmp" || exit 0
        [ "$(stat -c %s "$tmp")" -le 52428800 ] || { rm -f "$tmp"; echo empty; exit 0; }
        f="$dir/Pano-$(sha1sum "$tmp" | cut -c1-8).$ext"
        mv -f "$tmp" "$f"; echo image; echo "$f"; exit 0
      fi
      if printf '%s\n' "$types" | grep -q '^text/plain'; then
        timeout 5 wl-paste -n -t text/plain | head -c 10485760 > "$tmp" || exit 0
        [ -s "$tmp" ] || { rm -f "$tmp"; echo empty; exit 0; }
        # A copied path is the file itself.
        p=$(head -c 4096 "$tmp")
        case "$p" in "~/"*) p="$HOME/\${p#??}" ;; esac
        if [ "$(wc -l < "$tmp")" -le 1 ] && [ -e "$p" ]; then
          rm -f "$tmp"; echo files; echo "$p"; exit 0
        fi
        f="$dir/Not-$(sha1sum "$tmp" | cut -c1-8).txt"
        mv -f "$tmp" "$f"; echo text; echo "$f"; exit 0
      fi
      echo empty`, "sh", shelf.clipDir]
    // Last resort if the script itself wedges: stop it so Ctrl+V works again.
    onRunningChanged: if (running) clipboardGuard.restart(); else clipboardGuard.stop()
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = text.split("\n").filter(l => l !== "")
        var what = lines.length ? lines[0] : "empty"
        var paths = lines.slice(1)
        if (!paths.length) { shelf.pasted(0, "empty"); return }
        var fresh = paths.filter(p => !shelf.items.some(it => it.path === shelf.decode(p)))
        var added = shelf.addUrls(paths)
        shelf.pasted(fresh.length, fresh.length ? what : (added ? "known" : "empty"))
      }
    }
  }

  Timer {
    id: clipboardGuard
    interval: 15000
    onTriggered: clipboard.running = false
  }

  function open(path) { Quickshell.execDetached(["xdg-open", path]) }
  // Nautilus (Omarchy's default) can highlight the file; any other file
  // manager opens the containing folder.
  function reveal(path) {
    Quickshell.execDetached(["sh", "-c",
      "if command -v nautilus >/dev/null; then exec nautilus --select \"$1\"; else exec xdg-open \"$(dirname \"$1\")\"; fi",
      "sh", path])
  }
  function copyPaths() {
    if (!items.length || copier.running) return
    // Over stdin, not as an argument (arguments are visible to other users).
    copier.text = items.map(it => it.path).join("\n")
    copier.command = ["wl-copy"]
    copier.stdinEnabled = true
    copier.running = true
  }
  // One file onto the clipboard as a file (text/uri-list), so pasting in
  // Files, a browser upload or a chat app pastes the file itself.
  function copyFile(path) { return copyFiles([{ path: path }]) }
  // Every file at once (or the given ones), as files.
  function copyFiles(list) {
    var files = list || items
    if (!files.length || copier.running) return false
    copier.text = uriList(files) + "\r\n"
    copier.command = ["wl-copy", "--type", "text/uri-list"]
    copier.stdinEnabled = true
    copier.running = true
    return true
  }
  Process {
    id: copier
    property string text: ""
    command: ["wl-copy"]
    onExited: command = ["wl-copy"]
    onStarted: { write(text); text = ""; stdinEnabled = false }
  }
  function uriList(list) {
    return (list || items).map(it => fileUrl(it.path)).join("\r\n")
  }

  // Writes wait for the state dir to exist (first run only).
  property bool dirReady: false
  property bool saveQueued: false
  function save() {
    if (!dirReady) { saveQueued = true; return }
    store.setText(JSON.stringify(items))
  }

  Process {
    running: true
    command: ["mkdir", "-p", shelf.stateDir]
    onExited: {
      shelf.dirReady = true
      if (shelf.saveQueued) { shelf.saveQueued = false; shelf.save() }
    }
  }

  FileView {
    id: store
    path: shelf.storePath
    printErrors: false
    atomicWrites: true
    blockLoading: true
    onLoaded: {
      try {
        var parsed = JSON.parse(text())
        if (Array.isArray(parsed)) {
          // Only well-formed absolute paths, de-duplicated, at most `limit`.
          var seen = {}, clean = []
          for (var i = 0; i < parsed.length && clean.length < shelf.limit; i++) {
            var it = parsed[i]
            if (!it || typeof it.path !== "string" || it.path[0] !== "/" || seen[it.path]) continue
            seen[it.path] = true
            var e = shelf.entryFor(it.path)
            if (typeof it.added === "number") e.added = it.added
            clean.push(e)
          }
          shelf.setItems(clean)
        }
      } catch (e) {}
    }
  }

  // Files deleted or moved since they were shelved quietly drop out. Only
  // when the folder is still there: an unplugged drive or an offline share
  // must not empty the shelf.
  Process {
    id: prune
    property string input: ""
    // Paths go over stdin, not argv (argv is visible to other users).
    command: ["sh", "-c", `while IFS= read -r p; do
      if [ ! -e "$p" ]; then d=$(dirname -- "$p"); [ -d "$d" ] && [ -x "$d" ] && printf '%s\\n' "$p"; fi
    done`]
    stdinEnabled: true
    onStarted: { write(input); input = ""; stdinEnabled = false }
    onExited: stdinEnabled = true
    stdout: StdioCollector {
      onStreamFinished: {
        var missing = text.split("\n").filter(l => l !== "")
        if (missing.length) {
          shelf.setItems(shelf.items.filter(it => missing.indexOf(it.path) === -1))
          shelf.save()
        }
      }
    }
  }

  function pruneMissing() {
    if (!items.length || prune.running) return
    // One path per line; a name with a newline in it is left alone.
    prune.input = items.map(it => it.path).filter(p => p.indexOf("\n") === -1).join("\n") + "\n"
    prune.running = true
  }
}
