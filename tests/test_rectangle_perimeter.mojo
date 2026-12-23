from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import IntRect, rectangle_perimeter


def _check(rects: List[IntRect]) raises:
    var cells = List[Bool](length=144, fill=False)
    for r in rects:
        for i in range(r.left, r.right):
            for j in range(r.bottom, r.top):
                cells[(i + 5) * 12 + j + 5] = True
    var expected = 0
    for i in range(12, 132):
        if cells[i]:
            for delta in [-12, -1, 1, 12]:
                expected += Int(not cells[i + delta])
    assert_equal(Int(rectangle_perimeter(rects)), expected)


def test_all_unit_masks() raises:
    for mask in range(4096):
        var g = List[IntRect]()
        for i in range(12):
            if mask & (1 << i):
                var x = i % 4 - 2
                var y = i // 4 - 2
                g.append(IntRect(x, y, x + 1, y + 1))
        _check(g)


def test_coincident_events_and_holes() raises:
    _check([IntRect(0, 0, 1, 2), IntRect(1, 1, 2, 3)])
    _check([IntRect(-2, -2, 0, 0), IntRect(0, 0, 2, 2)])
    _check(
        [IntRect(-2, -2, 2, 2), IntRect(-1, -1, 1, 1), IntRect(-2, -2, 2, 2)]
    )
    _check(
        [
            IntRect(0, 0, 3, 1),
            IntRect(0, 2, 3, 3),
            IntRect(0, 1, 1, 2),
            IntRect(2, 1, 3, 2),
        ]
    )
    _check([IntRect(0, 0, 0, 3), IntRect(0, 2, 3, 2)])


def test_seeded_overlaps() raises:
    var s = UInt64(12301)
    for _ in range(500):
        var g = List[IntRect]()
        for _ in range(12):
            s = s * 6364136223846793005 + 1442695040888963407
            var a = Int(s % 9) - 4
            var b = Int((s >> 12) % 9) - 4
            var c = Int((s >> 24) % 9) - 4
            var d = Int((s >> 36) % 9) - 4
            g.append(IntRect(min(a, c), min(b, d), max(a, c), max(b, d)))
        _check(g)
        g.reverse()
        _check(g)


def test_extremes() raises:
    var b = 1000000000
    assert_true(rectangle_perimeter([IntRect(-b, -b, b, b)]) == 8000000000)
    with assert_raises():
        _ = rectangle_perimeter([IntRect(1, 0, 0, 0)])
    with assert_raises():
        _ = rectangle_perimeter([IntRect(-b - 1, 0, 0, 0)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
