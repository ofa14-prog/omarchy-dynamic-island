"""Every QML Text must set textFormat explicitly.

Qt's default (AutoText) renders anything that looks like HTML, and the
island shows untrusted text: track titles and artwork from any media player,
agent tool names, prompts and command output, file names on the shelf. With
HTML, that text could load remote images. Dynamic text must be PlainText;
only ShimmerText uses StyledText, and it escapes its input."""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
bad = []
for qml in sorted(root.rglob("*.qml")):
    lines = qml.read_text().split("\n")
    for i, line in enumerate(lines):
        if not re.search(r"(^|\s)Text \{", line):
            continue
        depth, j, block = 0, i, []
        while j < len(lines):
            block.append(lines[j])
            depth += lines[j].count("{") - lines[j].count("}")
            j += 1
            if depth <= 0:
                break
        body = "\n".join(block)
        if "textFormat" not in body:
            bad.append(f"{qml.relative_to(root)}:{i + 1}")
        elif "StyledText" in body and qml.name != "ShimmerText.qml":
            bad.append(f"{qml.relative_to(root)}:{i + 1} (StyledText outside ShimmerText)")
        elif "RichText" in body or "AutoText" in body or "MarkdownText" in body:
            bad.append(f"{qml.relative_to(root)}:{i + 1} (rich text format)")
# Drag.active must stay a binding: an assignment (e.g. in onReleased) removes it.
for qml in sorted(root.rglob("*.qml")):
    for i, line in enumerate(qml.read_text().split("\n")):
        if re.search(r"Drag\.active\s*=[^=]", line) and "Qt.binding" not in line:
            bad.append(f"{qml.relative_to(root)}:{i + 1} (assigns Drag.active, which destroys its binding)")

if bad:
    print("Text items without an explicit safe textFormat / other violations:")
    print("\n".join("  " + b for b in bad))
    sys.exit(1)

# Warnings only: hardcoded colors in pages should be Theme tokens (they ignore light mode).
hard = []
for qml in sorted((root / "pages").rglob("*.qml")):
    for i, line in enumerate(qml.read_text().split("\n")):
        if line.lstrip().startswith("//"):
            continue
        if re.search(r"Qt\.rgba\(\s*[\d.]+\s*,\s*[\d.]+\s*,\s*[\d.]+", line) or re.search(r'"#[0-9a-fA-F]{6,8}"', line):
            if '"#ffffff"' in line.lower():
                continue  # switch knob
            hard.append(f"{qml.relative_to(root)}:{i + 1}")
if hard:
    print(f"warning: {len(hard)} hardcoded color(s) in pages (use Theme tokens):")
    print("\n".join("  " + h for h in hard))
print("qml: every Text sets a safe textFormat")
