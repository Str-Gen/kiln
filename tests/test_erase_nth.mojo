from std.testing import TestSuite, assert_equal
from datastructures import erase_nth


def _model(data: List[UInt8], pat: List[UInt8], index: Int) -> List[UInt8]:
    var i = 0
    var j = len(data)
    var goal = index if index >= 0 else -(index + 1)
    var m = len(pat)
    if m:
        while j - i >= m:
            var at = i if index >= 0 else j - m
            var equal = True
            for k in range(m):
                equal = equal and data[at + k] == pat[k]
            if equal and not goal:
                var outp = data.copy()
                for _ in range(m):
                    _ = outp.pop(at)
                return outp^
            goal -= Int(equal)
            if index >= 0:
                i += m if equal else 1
            else:
                j -= m if equal else 1
    return data.copy()


def test_disjoint_direction() raises:
    var x: List[UInt8] = [97, 98, 97, 98, 97]
    var p: List[UInt8] = [97, 98, 97]
    var y: List[UInt8] = [65, 98, 65]
    var a: List[UInt8] = [98, 97]
    var b: List[UInt8] = [97, 98]
    assert_equal(erase_nth(x, p, 0), a)
    assert_equal(erase_nth(x, p, -1), b)
    assert_equal(erase_nth(x, p, -2), x)
    assert_equal(erase_nth(x, y, 0), x)
    assert_equal(erase_nth[8, True](x, y, -1), b)
    assert_equal(erase_nth(x, x[:3], 0), a)


def test_deterministic_search() raises:
    var u = UInt64(20261227)
    for s in range(275):
        var x = List[UInt8]()
        for _ in range(s % 137):
            u = u * 6364136223846793005 + 1442695040888963407
            x.append(UInt8((u >> 32) % 3))
        var p = List[UInt8]()
        p.extend(x[: min(len(x), s % 15)])
        for k in [Int.min, -3, -2, -1, 0, 1, 2, Int.max]:
            var want = _model(x, p, k)
            comptime for w in [1, 8, 16, 32, 64]:
                assert_equal(erase_nth[w](x, p, k), want)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
