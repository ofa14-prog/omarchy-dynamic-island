"""Regression tests for the compact multi-agent layout."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def segment_width(total, gap, count):
    return (total - gap * (count - 1)) / count


class SplitLayoutTests(unittest.TestCase):
    def test_one_two_and_three_agents_fill_the_width_equally(self):
        for count in (1, 2, 3):
            width = segment_width(360, 6, count)
            positions = [i * (width + 6) for i in range(count)]
            self.assertAlmostEqual(positions[-1] + width, 360)
            self.assertEqual(len(positions), count)

    def test_qml_keeps_three_agent_cap_and_dynamic_count(self):
        island = (ROOT / "Island.qml").read_text()
        compact = (ROOT / "pages" / "CompactView.qml").read_text()
        self.assertIn("keep = keep.slice(0, 3)", island)
        self.assertIn("[0, 1, 2].slice(0, island.splitCount)", island)
        self.assertIn("[0, 1, 2].slice(0, island.splitCount)", compact)
        self.assertIn("island.splitGap * (island.splitCount - 1)", compact)


if __name__ == "__main__":
    unittest.main()
