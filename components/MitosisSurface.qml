import QtQuick

// Biological 5-phase mitosis & cellular membrane SDF surface: draws 1, 2, or 3
// agent pills in a single GPU pass from shaders/mitosis.frag so cells undergo
// internal cleavage, figure-8 constriction, hourglass necking, and clean
// elastic abscission/coalescence with a continuous double-layer membrane rim.
ShaderEffect {
  id: mitosis

  readonly property size size: Qt.size(width, height)
  property vector4d p0: Qt.vector4d(0, 0, 0, 0)
  property vector4d p1: Qt.vector4d(0, 0, 0, 0)
  property vector4d p2: Qt.vector4d(0, 0, 0, 0)
  property vector4d blendK: Qt.vector4d(0, 0, 0, 0)
  property vector4d seam01: Qt.vector4d(0, 0, 0, 0)
  property vector4d seam12: Qt.vector4d(0, 0, 0, 0)
  property vector4d params: Qt.vector4d(1, 0, 0, -1)
  property color tint: Qt.rgba(0.05, 0.06, 0.08, 0.86)
  property color accent: Qt.rgba(0.45, 0.88, 1.0, 1.0)

  fragmentShader: Qt.resolvedUrl("../shaders/mitosis.frag.qsb")
  blending: true
}
