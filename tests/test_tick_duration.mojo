from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import trunc, ceil, floor, round
from datastructures import (
    StaticRatio,
    DivisionRounding,
    rounded_div_rem,
    Truncate,
    TickDuration,
    TickRounding,
    RoundEven,
    RoundUp,
    RoundDown,
)


struct Away(TickRounding):
    @staticmethod
    def increment(
        negative: Bool, odd: Bool, remainder: UInt128, denominator: UInt128
    ) -> Bool:
        return remainder != 0


def check[n: Int, d: Int, x: Int, y: Int]() raises:
    for count in range(-1024, 1025):
        var value = TickDuration[n, d](count)
        var exact = Float64(count * n * y) / Float64(x * d)
        assert_equal(value.convert[x, y]().count(), Int(trunc(exact)))
        assert_equal(
            value.convert[x, y, RoundDown]().count(), Int(floor(exact))
        )
        assert_equal(value.convert[x, y, RoundUp]().count(), Int(ceil(exact)))
        assert_equal(
            value.convert[x, y, RoundEven]().count(), Int(round(exact))
        )
        assert_equal(
            value.convert[x, y, Away]().count(),
            Int(floor(exact) if count < 0 else ceil(exact)),
        )


def test_policies_against_exact_small_operands() raises:
    check[1, 2, 1, 1]()
    check[7, 3, 5, 11]()
    check[5, 19, 3, 2]()
    check[2, 7, 10, 35]()
    check[1001, 30000, 1, 1000]()
    check[1, 1000000000, 60, 1]()
    assert_true(TickDuration[1](1) < TickDuration[1](2))
    assert_true(TickDuration[1, 4](1) == TickDuration[1, 4](1))


def test_signed_limits_and_ties() raises:
    for k in [Int.min, Int.min + 1, -1, 0, 1, Int.max - 1, Int.max]:
        var v = TickDuration[60, 90](k)
        assert_equal(v.convert[2, 3]().count(), k)
        var third = k // 3
        var rem = k % 3
        var adjusted = third * 2 + (2 * rem) // 3
        if k < 0 and rem:
            adjusted += 1
        assert_equal(v.convert[1]().count(), adjusted)
        var sec = TickDuration[1](k)
        assert_equal(sec.count(), k)
        if k < Int.min // 2 or k > Int.max // 2:
            with assert_raises():
                _ = sec.convert[1, 2]()
    assert_equal(TickDuration[2](Int.min // 2).convert[1]().count(), Int.min)
    for i in range(-128, 128):
        var val = TickDuration[1, 2](2 * i + 1)
        assert_equal(val.convert[1, 1, RoundEven]().count(), i + i % 2)
        assert_equal(val.convert[1, 1, RoundUp]().count(), i + 1)
        assert_equal(val.convert[1, 1, RoundDown]().count(), i)


def test_equal_period_products_at_the_word_boundary() raises:
    comptime L = Int.max
    for count in [Int.min, -1, 0, 1, Int.max]:
        var value = TickDuration[L, L - 1](count)
        assert_equal(value.convert[L, L - 1]().count(), count)
        var whole = TickDuration[L, L](count)
        assert_equal(whole.convert[L - 1, L - 1]().count(), count)


def test_wide_product_and_rounding_overflow() raises:
    # L(L-3)=(L-1)(L-2)-2. The unreduced count product needs 189 bits.
    comptime L = Int.max
    comptime Small = TickDuration[L, L - 1]
    comptime Big = TickDuration[L - 2, L - 3]
    assert_equal(Small(L).convert[L - 2, L - 3]().count(), L - 1)
    assert_equal(Small(L).convert[L - 2, L - 3, RoundEven]().count(), L)
    assert_equal(Small(Int.min).convert[L - 2, L - 3]().count(), Int.min + 1)
    assert_equal(
        Small(Int.min).convert[L - 2, L - 3, RoundEven]().count(), Int.min
    )
    assert_equal(Big(L).convert[L, L - 1]().count(), L)
    with assert_raises():
        _ = Big(L).convert[L, L - 1, RoundUp]()
    with assert_raises():
        _ = Big(Int.min).convert[L, L - 1, RoundDown]()
    assert_equal(TickDuration[1, L](L).convert[L - 2, 1, RoundUp]().count(), 1)
    assert_equal(TickDuration[L](0).convert[1, L]().count(), 0)
    with assert_raises():
        _ = TickDuration[L](1).convert[1, L]()


def test_common_period_as_a_duration() raises:
    comptime Frame = StaticRatio[1001, 30000]
    comptime Sample = StaticRatio[1, 48000]
    comptime Tick = type_of(Frame().gcd(Sample()))
    var frame = TickDuration[Frame.numerator, Frame.denominator](1)
    var sample = TickDuration[Sample.numerator, Sample.denominator](1)
    assert_equal(
        frame.convert[Tick.numerator, Tick.denominator]().count(), 8008
    )
    assert_equal(sample.convert[Tick.numerator, Tick.denominator]().count(), 5)


def _check_rounding[R: TickRounding](rule: DivisionRounding) raises:
    for count in range(-4097, 4098):
        var value = TickDuration[1001, 30000](count)
        var q, _ = rounded_div_rem(Int128(count) * 1001, Int128(30), rule)
        assert_equal(value.convert[1, 1000, R]().count(), Int(q))


def test_tick_policies_match_wide_division() raises:
    _check_rounding[Truncate](DivisionRounding.toward_zero)
    _check_rounding[RoundEven](DivisionRounding.nearest_even)
    _check_rounding[RoundUp](DivisionRounding.up)
    _check_rounding[RoundDown](DivisionRounding.down)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
