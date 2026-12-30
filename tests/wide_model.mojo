"""Independent models using arbitrarily large signed integers."""
from std.memory import bitcast
from std.testing import assert_equal, assert_true
from datastructures import (
    BigInt,
    DivisionRounding,
    WideIntegerError,
    checked_multiply_add,
)


def exact[d: DType](value: Scalar[d]) raises -> BigInt:
    var raw = bitcast[.uint128](value)
    var result = (
        BigInt.from_unsigned(UInt64(raw >> 64)) << 64
    ) + BigInt.from_unsigned(UInt64(raw))
    comptime if d == DType.int128:
        if value < 0:
            return result - (BigInt(1) << 128)
    return result^


def check_sum[d: DType](x: Scalar[d], y: Scalar[d], z: Scalar[d]) raises:
    var want = exact(x) * exact(y) + exact(z)
    var valid = exact(Scalar[d].min) <= want and want <= exact(Scalar[d].max)
    var got: Scalar[d]
    try:
        got = checked_multiply_add(x, y, z)
    except err:
        assert_equal(err, WideIntegerError.overflow)
        assert_true(not valid)
        return
    assert_true(valid)
    assert_equal(exact(got), want)
    assert_equal(got, x * y + z)


def check_lanes[d: DType, w: SIMDLength]() raises:
    var x = SIMD[d, w](19)
    var y = SIMD[d, w](7)
    var z = SIMD[d, w](3)
    comptime for i in range(Int(w)):
        x[i] += Scalar[d](i)
    assert_equal(checked_multiply_add(x, y, z), x * y + z)
    for i in range(Int(w)):
        var bad = x
        bad[i] = Scalar[d].max
        try:
            _ = checked_multiply_add(bad, y, z)
        except err:
            assert_equal(err, WideIntegerError.overflow)
            continue
        assert_true(False)


def rounding_rules() -> List[DivisionRounding]:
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


def rounded_ratio(
    a: BigInt, b: BigInt, rule: DivisionRounding
) raises -> BigInt:
    # Order candidates from negative to positive. Compare their distances
    # to the exact rational independently of the product sign.
    comptime R = DivisionRounding
    var lo, r = a.floor_div_rem(b)
    if not r:
        return lo^
    var hi = lo + BigInt(1)
    if rule == R.euclidean:
        return lo^ if b > BigInt(0) else hi^
    if rule == R.down:
        return lo^
    if rule == R.up:
        return hi^
    if rule != R.toward_zero and rule != R.away_zero:
        var left = r.magnitude()
        var right = (a - hi * b).magnitude()
        if left != right:
            return lo^ if left < right else hi^
        if rule == R.nearest_even or rule == R.nearest_odd:
            return (
                lo^ if Bool(lo & BigInt(1)) == (rule == R.nearest_odd) else hi^
            )
        if rule == R.nearest_down:
            return lo^
        if rule == R.nearest_up:
            return hi^
    var toward = rule == R.toward_zero or rule == R.nearest_zero
    return lo^ if toward == (lo >= BigInt(0)) else hi^


def operands(mut seed: UInt64) -> UInt128:
    seed = seed * 6364136223846793005 + 1442695040888963407
    var high = UInt128(seed) << 64
    seed = seed * 6364136223846793005 + 1442695040888963407
    return high | UInt128(seed)
