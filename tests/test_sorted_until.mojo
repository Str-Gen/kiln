"""Check adjacency, ties, NaNs, seams and comparator call counts."""
from std.math import nan, inf
from std.testing import TestSuite, assert_equal
from datastructures import sorted_until


def test_all_short_ternary_inputs() raises:
    var count = 1
    for n in range(9):
        for bits in range(count):
            var data = List[Int8]()
            data.append(127)
            var key = bits
            for _ in range(n):
                data.append(Int8(key % 3 - 1))
                key //= 3
            data.append(-128)
            var a = data[1 : n + 1]
            var up = n
            var down = n
            var strict_up = n
            var strict_down = n
            for i in range(1, n):
                if a[i] < a[i - 1]:
                    up = min(up, i)
                if a[i] > a[i - 1]:
                    down = min(down, i)
                if a[i] <= a[i - 1]:
                    strict_up = min(strict_up, i)
                if a[i] >= a[i - 1]:
                    strict_down = min(strict_down, i)
            assert_equal(sorted_until(a), up)
            assert_equal(sorted_until[descending=True](a), down)
            assert_equal(sorted_until[strict=True](a), strict_up)
            assert_equal(
                sorted_until[descending=True, strict=True](a), strict_down
            )
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                assert_equal(sorted_until[width=w](a), up)
                assert_equal(sorted_until[width=w, descending=True](a), down)
                assert_equal(sorted_until[width=w, strict=True](a), strict_up)
                assert_equal(
                    sorted_until[width=w, strict=True, descending=True](a),
                    strict_down,
                )
        count *= 3


def test_first_bad_right_endpoint() raises:
    var data = List[UInt16]()
    for i in range(208):
        data.append(UInt16(i))
    var shuffled = data.copy()
    for i in range(1, len(shuffled)):
        var j = (i * 919 + 71) % (i + 1)
        var temp = shuffled[i]
        shuffled[i] = shuffled[j]
        shuffled[j] = temp
    sort(shuffled)
    assert_equal(sorted_until(shuffled), len(shuffled))
    for pos in range(2, len(data)):
        data[pos] = 0
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            assert_equal(sorted_until[width=w](data[1:]), pos - 1)
            assert_equal(sorted_until[width=w, strict=True](data[1:]), pos - 1)
        data[pos] = UInt16(pos)


@fieldwise_init
struct _Entry(Movable):
    var rank: Int
    var tag: String


def test_tagged_equivalence_and_visits() raises:
    var a = List[_Entry]()
    for value in [2, 4, 4, 4, 3, 5]:
        a.append(_Entry(value, String(len(a))))
    var calls = List[String]()

    def before(x: _Entry, y: _Entry) {mut calls} -> Bool:
        calls.append(x.tag + y.tag)
        return x.rank < y.rank

    assert_equal(sorted_until(a, before), 4)
    var want: List[String] = ["10", "21", "32", "43"]
    assert_equal(calls, want)
    calls.clear()
    assert_equal(sorted_until[strict=True](a, before), 2)
    var strict: List[String] = ["01", "12"]
    assert_equal(calls, strict)
    assert_equal(sorted_until[descending=True](a, before), 1)
    assert_equal(a[4].tag, "4")


def test_partial_numeric_order() raises:
    var q = nan[.float32]()
    var hi = inf[.float32]()
    var a: List[Float32] = [-hi, -0.0, 0, 1, q, -1, 3, hi, 4]
    assert_equal(sorted_until(a), 8)
    assert_equal(sorted_until[strict=True](a), 2)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(sorted_until[width=w](a), 8)
        assert_equal(sorted_until[width=w, strict=True](a), 2)
        assert_equal(sorted_until[width=w, strict=True](a[2:]), 2)
        assert_equal(sorted_until[width=w, descending=True](a[3:]), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
