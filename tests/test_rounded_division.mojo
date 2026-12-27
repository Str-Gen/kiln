from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import DivisionRounding, WideIntegerError, rounded_div_rem


def _cases() -> List[DivisionRounding]:
    comptime R = DivisionRounding
    return [
        R.toward_zero,
        R.away_zero,
        R.down,
        R.up,
        R.euclidean,
        R.nearest_zero,
        R.nearest_away,
        R.nearest_down,
        R.nearest_up,
        R.nearest_even,
        R.nearest_odd,
    ]


def _model(x: Int, y: Int, mode: Int) -> Int:
    # Order candidates from negative to positive, independently of
    # their magnitudes. Compare absolute distances to the dividend.
    var lo = x // y
    var hi = lo + 1
    var a = abs(x - y * lo)
    var b = abs(x - y * hi)
    if a == 0:
        return lo
    if mode >= 5 and a != b:
        return lo if a < b else hi
    if mode == 0 or mode == 5:
        return hi if lo < 0 else lo
    if mode == 1 or mode == 6:
        return lo if lo < 0 else hi
    if mode == 2 or mode == 7:
        return lo
    if mode == 3 or mode == 8:
        return hi
    if mode == 4:
        return lo if y > 0 else hi
    return lo if (lo & 1) == mode - 9 else hi


def test_all_modes() raises:
    var modes = _cases()
    for i in range(len(modes)):
        for x in range(-39, 40):
            for y in range(-19, 20):
                if not y:
                    continue
                var q, r = rounded_div_rem(Int128(x), Int128(y), modes[i])
                var want = _model(x, y, i)
                assert_equal(Int(q), want)
                assert_equal(Int(r), x - y * want)
                if x >= 0 and y > 0:
                    var u, s = rounded_div_rem(UInt128(x), UInt128(y), modes[i])
                    var rem = x - y * want
                    assert_equal(Int(u), want)
                    assert_equal(s.negative, rem < 0)
                    assert_equal(Int(s.magnitude), abs(rem))


def test_extreme_divisors_and_signed_residual() raises:
    var q, r = rounded_div_rem(Int128(1), Int128.min, DivisionRounding.down)
    assert_true(q == -1 and r == Int128.min + 1)
    var u, s = rounded_div_rem(UInt128(1), UInt128.max, DivisionRounding.up)
    assert_true(u == 1 and s.negative and s.magnitude == UInt128.max - 1)
    assert_true(s.wrapped() == 2)
    for mode in _cases():
        var a, b = rounded_div_rem(Int128.min, Int128(1), mode)
        assert_true(a == Int128.min and b == 0)
        var x, y = rounded_div_rem(Int128.min, Int128.min, mode)
        assert_true(x == 1 and y == 0)
        var top, bottom = rounded_div_rem(UInt128.max, UInt128(1), mode)
        assert_true(
            top == UInt128.max and not bottom.negative and bottom.magnitude == 0
        )


def test_bad_division() raises:
    with assert_raises[WideIntegerError]():
        _ = rounded_div_rem(Int128(0), Int128(0))
    with assert_raises[WideIntegerError]():
        _ = rounded_div_rem(UInt128.max, UInt128(0))
    with assert_raises[WideIntegerError]():
        _ = rounded_div_rem(Int128.min, Int128(-1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
