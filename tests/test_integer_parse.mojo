from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IntegerTextError, parse_integer
from integer_text_model import spelling


def _bounds[dtype: DType]() raises:
    comptime T = Scalar[dtype]
    for base in range(2, 37):
        for v in [T.min, T.max, T(0), T(1)]:
            var digits = spelling(v, base)
            var token = String("@") + digits.upper() + "?#"
            var expected = digits.byte_length()
            var data = token.as_bytes()[1:]
            comptime for width in [1, 8, 16, 32]:
                var value, n = parse_integer[dtype, width](data, base)
                assert_equal(v, value)
                assert_equal(n, expected)
            if v != 0 and (v == T.max or v == T.min):
                var overflow = digits + "0!"
                with assert_raises(
                    error=IntegerTextError.out_of_range(expected + 1)
                ):
                    _ = parse_integer[dtype, 8](overflow.as_bytes(), base)


def test_all_widths_and_radices() raises:
    comptime for dtype in [
        DType.int8,
        DType.uint8,
        DType.int16,
        DType.uint16,
        DType.int32,
        DType.uint32,
        DType.int64,
        DType.uint64,
    ]:
        _bounds[dtype]()


def test_limits_and_syntax() raises:
    for s in ["", "-", "+1", "--2", " 3", "\t5", "π", "\0", "z", "-z"]:
        with assert_raises(error=IntegerTextError.invalid_syntax()):
            _ = parse_integer[DType.int64](StringSpan(s).as_bytes())
    for s in ["-0", "-1", "+1", "\t0"]:
        with assert_raises(error=IntegerTextError.invalid_syntax()):
            _ = parse_integer[DType.uint64, 8](StringSpan(s).as_bytes())
    for base in [Int.min, -2, 0, 1, 37, Int.max]:
        with assert_raises(error=IntegerTextError.invalid_base()):
            _ = parse_integer[DType.int16](StringSpan("").as_bytes(), base)
    assert_equal(
        parse_integer[DType.int8](StringSpan("-0.5").as_bytes()), (Int8(0), 2)
    )
    assert_equal(
        parse_integer[DType.uint8](StringSpan("0xFF").as_bytes(), 16),
        (UInt8(0), 1),
    )
    with assert_raises(error=IntegerTextError.out_of_range(20)):
        _ = parse_integer[DType.int64, 16](
            StringSpan("-9223372036854775809!").as_bytes()
        )
    with assert_raises(error=IntegerTextError.out_of_range(20)):
        _ = parse_integer[DType.uint64, 8](
            StringSpan("18446744073709551616").as_bytes()
        )
    with assert_raises(error=IntegerTextError.out_of_range(19)):
        _ = parse_integer[DType.int64, 8](
            StringSpan("9223372036854775808").as_bytes()
        )


def test_offset_tail_and_long_overflow() raises:
    var data = List[UInt8](length=4099, fill=48)
    data[4097] = 57
    data[4098] = 255
    for start in range(32):
        var (zero, count) = parse_integer[DType.uint8, 32](Span(data)[start:])
        assert_equal(zero, UInt8(9))
        assert_equal(count, 4098 - start)
    data[1] = 49
    comptime for width in [1, 8, 16, 32]:
        with assert_raises(error=IntegerTextError.out_of_range(4097)):
            _ = parse_integer[DType.uint64, width](Span(data)[1:])
    for n in range(1, 100):
        data[n + 1] = 35
        var token = Span(data)[1 : n + 2]
        if n <= 3:
            assert_equal(parse_integer[DType.int8, 16](token)[1], n)
        else:
            with assert_raises(error=IntegerTextError.out_of_range(n)):
                _ = parse_integer[DType.int8, 16](token)
        data[n + 1] = 48


def test_overlapping_stdlib_grammar() raises:
    var seed = UInt64(22471)
    for base in range(2, 37):
        for i in range(64):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var value = Int64(seed >> 3)
            if i % 2:
                value = -value
            var digits = spelling(value, base)
            var text = digits.upper() if i % 3 else digits.copy()
            var token = text + "!"
            var got, n = parse_integer[DType.int64, 8](token.as_bytes(), base)
            assert_equal(Int(got), atol(text, base))
            assert_equal(got, value)
            assert_equal(n, text.byte_length())


def test_every_terminator_position() raises:
    var data = List[UInt8](length=128, fill=48)
    for i in range(1, 128):
        data[i] = 95
        comptime for width in [1, 8, 16, 32]:
            var got, n = parse_integer[DType.uint32, width](data, 36)
            assert_equal(got, UInt32(0))
            assert_equal(n, i)
        data[i] = 48


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
