"""Regression tests for the 1/2/3-agent compact layout and biological SDF mitosis."""

import math
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def segment_width(total, gap, count):
    return (total - gap * (count - 1)) / count


def compute_blend_k(gap, hh, k_max, rest_gap):
    if gap < -40:
        return 0.0
    if gap < 0:
        dx = max(0.0, hh + gap * 0.5)
        k_flush = 6.0 * (math.sqrt(dx * dx + hh * hh) - hh)
        return min(k_max, k_flush)
    snap_end = k_max / 3.0 + 0.35
    if gap <= snap_end:
        return k_max
    t = max(0.0, min(1.0, (gap - snap_end) / (rest_gap - snap_end)))
    smoother = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
    return k_max * (1.0 - smoother)


class SplitLayoutTests(unittest.TestCase):
    def test_one_two_and_three_agents_fill_the_width_equally(self):
        for gap in (6, 10):
            for count in (1, 2, 3):
                width = segment_width(360, gap, count)
                positions = [i * (width + gap) for i in range(count)]
                self.assertAlmostEqual(positions[-1] + width, 360)
                self.assertEqual(len(positions), count)

    def test_smin_blend_k_flush_snap_and_resting_disconnect(self):
        hh = 17.0
        rest_gap = 10.0
        k_max = min(hh * 1.75, rest_gap * 2.55)
        # During overlap (gap < 0), k_flush keeps top/bottom strictly flush (zero bulge)
        gap_overlap = -min(14.0, hh * 0.78)
        k_ov = compute_blend_k(gap_overlap, hh, k_max, rest_gap)
        dx = hh + gap_overlap * 0.5
        d_top = math.sqrt(dx * dx + hh * hh) - hh
        self.assertAlmostEqual(d_top - k_ov / 6.0, 0.0, places=5)
        # Mid-pinch (gap = 4px) maintains full k_max for figure-8 / hourglass bridge
        self.assertAlmostEqual(compute_blend_k(4.0, hh, k_max, rest_gap), k_max)
        # Snap occurs strictly before resting gap (g_snap = k_max / 3 < rest_gap)
        self.assertLess(k_max / 3.0, rest_gap)
        # At resting gap, k returns to 0 so separated pills are 100% undistorted capsules
        self.assertAlmostEqual(compute_blend_k(rest_gap, hh, k_max, rest_gap), 0.0)

    def test_qml_keeps_three_agent_cap_and_mitosis_surface(self):
        island = (ROOT / "Island.qml").read_text()
        compact = (ROOT / "pages" / "CompactView.qml").read_text()
        self.assertIn("keep = keep.slice(0, 3)", island)
        self.assertIn("MitosisSurface {", island)
        self.assertIn("function evaluateMitosis(totalW, totalH, u)", island)
        self.assertIn("function computeBlendK(gap, hh, kMax, restGap)", island)
        self.assertIn("function splitCellWidth(total, count, index)", island)
        self.assertIn("[0, 1, 2].slice(0, island.mitosisCellCount)", compact)
        self.assertIn("island.mitosisState.cells[modelData]", compact)

    def test_mitosis_uses_vsync_frame_time_and_compiled_shader(self):
        island = (ROOT / "Island.qml").read_text()
        frag = (ROOT / "shaders" / "mitosis.frag").read_text()
        qsb = ROOT / "shaders" / "mitosis.frag.qsb"
        surface = (ROOT / "components" / "MitosisSurface.qml").read_text()

        self.assertIn("FrameAnimation {", island)
        self.assertIn("onTriggered: island.advanceMitosis(frameTime)", island)
        self.assertIn("Math.min(Math.max(Number(dt) || 0, 0), 0.05)", island)
        self.assertIn("var maxSubstep = 1 / 60", island)
        self.assertIn("membrane: true", island)
        self.assertIn("float smin(float a, float b, float k)", frag)
        self.assertIn("seam01", frag)
        self.assertIn("seam12", frag)
        self.assertIn("shaders/mitosis.frag.qsb", surface)
        self.assertTrue(qsb.is_file() and qsb.stat().st_size > 1000)


if __name__ == "__main__":
    unittest.main()
