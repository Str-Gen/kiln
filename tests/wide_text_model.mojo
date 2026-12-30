"""A two-word BigInt model for fixed-width 128-bit text."""

from std.memory import bitcast
from std.testing import assert_equal
from datastructures import BigInt, integer_string


def as_big[dtype: DType, //](x: Scalar[dtype]) raises -> BigInt:
    var u = bitcast[.uint128](x)
    var hi = BigInt.from_unsigned(UInt64(u >> 64))
    var value = (hi << 64) + BigInt.from_unsigned(UInt64(u))
    comptime if dtype == DType.int128:
        if x < 0:
            value = value - (BigInt(1) << 128)
    return value^


def check_text[dtype: DType, //](x: Scalar[dtype], base: Int) raises:
    var number = as_big(x)
    var ref_text = number.to_string(base)
    var upper = ref_text.upper()
    comptime for w in [1, 8, 16, 32]:
        assert_equal(integer_string[w](x, base), ref_text)
        assert_equal(integer_string[w, True](x, base), upper)
    assert_equal(BigInt.parse(integer_string(x, base), base), number)
    if base == 10:
        assert_equal(integer_string(x), String(x))
    elif base == 2:
        assert_equal(integer_string(x, 2), bin(x, prefix=""))
    elif base == 8:
        assert_equal(integer_string(x, 8), oct(x, prefix=""))
    elif base == 16:
        assert_equal(integer_string(x, 16), hex(x, prefix=""))


def draw(mut state: UInt64) -> UInt128:
    state = state * 6364136223846793005 + 1442695040888963407
    var u = UInt128(state) << 64
    state = state * 6364136223846793005 + 1442695040888963407
    return u | UInt128(state)
