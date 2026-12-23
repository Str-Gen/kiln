from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import IntPoint, farthest_pair


def _check(p: List[IntPoint]) raises:
    var r = farthest_pair(p)
    assert_true(Bool(r) == (len(p) >= 2))
    if len(p) < 2:
        return
    var best = -1
    var a = -1
    var b = -1
    for i in range(len(p)):
        for j in range(i + 1, len(p)):
            var dx = p[i].x - p[j].x
            var dy = p[i].y - p[j].y
            var d = dx * dx + dy * dy
            if d > best:
                a = i
                b = j
                best = d
    assert_equal(r.value().first, a)
    assert_equal(r.value().second, b)
    assert_equal(r.value().squared_distance, best)


def test_masks_permutations_and_duplicates() raises:
    for mask in range(4096):
        var p = List[IntPoint]()
        for j in range(12):
            var i = (j * 7 + 1) % 12
            if mask & (1 << i):
                p.append(IntPoint(i % 4 - 2, i // 4 - 1))
        _check(p)
        p.reverse()
        if len(p):
            p.append(p[0].copy())
        _check(p)
    _check([IntPoint(4, 4), IntPoint(4, 4), IntPoint(4, 4)])
    _check([IntPoint(0, 0), IntPoint(-1, 0), IntPoint(-1, 0), IntPoint(0, 0)])


def test_seeded_clouds() raises:
    var s = UInt64(12101)
    for n in range(1, 151):
        var p = List[IntPoint]()
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            p.append(
                IntPoint(Int(s >> 32) % 997 - 498, Int((s >> 12) % 991) - 495)
            )
        _check(p)


def test_extreme_coordinates_and_ties() raises:
    var b = 1000000000
    _check([IntPoint(b, b), IntPoint(-b, -b)])
    _check(
        [
            IntPoint(b, -b),
            IntPoint(b, b),
            IntPoint(-b, b),
            IntPoint(-b, -b),
            IntPoint(0, 0),
        ]
    )
    _check(
        [
            IntPoint(b, b),
            IntPoint(0, 0),
            IntPoint(-b, -b + 1),
            IntPoint(b - 1, b - 1),
        ]
    )
    with assert_raises():
        _ = farthest_pair([IntPoint(Int.min, 0)])
    with assert_raises():
        _ = farthest_pair([IntPoint(0, 1), IntPoint(1, 1000000001)])


def test_sorted_collinear() raises:
    var p = List[IntPoint]()
    for i in range(65537):
        p.append(IntPoint(42, i))
    var r = farthest_pair(p)
    assert_equal(r.value().first, 0)
    assert_equal(r.value().second, 65536)
    assert_equal(r.value().squared_distance, 4294967296)


def test_parallel_antipodal_edges() raises:
    for width in range(1, 21):
        for height in range(1, 17):
            _check(
                [
                    IntPoint(width, height),
                    IntPoint(width, 0),
                    IntPoint(0, height),
                    IntPoint(0, 0),
                    IntPoint(width // 2, 0),
                    IntPoint(0, height // 2),
                ]
            )
    _check(
        [
            IntPoint(3, 4),
            IntPoint(-4, 3),
            IntPoint(-3, -4),
            IntPoint(4, -3),
            IntPoint(5, 0),
            IntPoint(-5, 0),
            IntPoint(-4, -3),
            IntPoint(4, 3),
        ]
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
