from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import IntPoint, doubled_signed_area
from datastructures.signed_area import _add_area

comptime P = IntPoint
comptime W = SIMD[DType.int128, 1]


def _fan(ring: List[P]) -> W:
    var area = W(0)
    for i in range(2, len(ring)):
        var ax = W(ring[i - 1].x) - W(ring[0].x)
        var ay = W(ring[i - 1].y) - W(ring[0].y)
        var bx = W(ring[i].x) - W(ring[0].x)
        var by = W(ring[i].y) - W(ring[0].y)
        area += ax * by - ay * bx
    return area


def test_all_short_rings() raises:
    var count = 1
    for n in range(6):
        for code in range(count):
            var ring = List[P]()
            var shifted = List[P]()
            var rest = code
            for _ in range(n):
                var x = rest % 3 - 1
                var y = (rest // 3) % 3 - 1
                rest //= 9
                ring.append(P(x, y))
                shifted.append(P(x + 999999999, y - 999999999))
            var expected = _fan(ring)
            assert_equal(doubled_signed_area(ring), expected)
            assert_equal(doubled_signed_area(shifted), expected)
            if n:
                shifted.append(shifted[0].copy())
                assert_equal(doubled_signed_area(shifted), expected)
            ring.reverse()
            assert_equal(doubled_signed_area(ring), -expected)
        count *= 9


def test_multiple_windings_and_cancellation() raises:
    var b = 1000000000
    var square: List[P] = [P(-b, -b), P(b, -b), P(b, b), P(-b, b)]
    var path = List[P]()
    for _ in range(32769):
        for p in square:
            path.append(p.copy())
    var exact = W(b) * W(b) * W(8) * W(32769)
    assert_true(exact > W(Int.max))
    assert_equal(doubled_signed_area(path), exact)
    assert_equal(_fan(path), exact)
    path.reverse()
    assert_equal(doubled_signed_area(path), -exact)
    var end = len(path)
    for i in range(end - 1, -1, -1):
        path.append(path[i].copy())
    assert_equal(doubled_signed_area(path), W(0))
    assert_equal(
        doubled_signed_area([P(0, 0), P(7, 7), P(0, 7), P(7, 0)]), W(0)
    )


def test_reject_all_out_of_domain_vertices() raises:
    for bad in [Int.min, -1000000001, 1000000001, Int.max]:
        for p in [P(bad, 0), P(0, bad)]:
            with assert_raises():
                _ = doubled_signed_area([p.copy()])
            with assert_raises():
                _ = doubled_signed_area([P(0, 0), p.copy(), P(0, 3)])
            with assert_raises():
                _ = doubled_signed_area([P(0, 0), P(1, 1), P(0, 2), p.copy()])


def test_accumulator_at_its_boundaries() raises:
    for x in [1, 2000000000000000000, Int.max]:
        assert_equal(_add_area(W.max - W(x), x), W.max)
        assert_equal(_add_area(W.min + W(x), -x), W.min)
        with assert_raises():
            _ = _add_area(W.max - W(x) + 1, x)
        with assert_raises():
            _ = _add_area(W.min + W(x) - 1, -x)
    assert_equal(_add_area(0, Int.min), W(Int.min))
    assert_equal(_add_area(W.min, 0), W.min)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
