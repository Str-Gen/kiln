from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IntegerTextError, format_integer, parse_integer
from integer_text_model import spelling


def _case[
    dtype: DType, //, width: Int, upper: Bool
](x: Scalar[dtype], base: Int, offset: Int) raises:
    var expected = spelling(x, base)
    comptime if upper:
        expected = expected.upper()
    var n = expected.byte_length()
    var bytes = List[UInt8](length=offset + n + 3, fill=198)
    var written = format_integer[width, upper](
        x, Span(bytes)[offset : offset + n + 1], base
    )
    assert_equal(written, n)
    for i in range(len(bytes)):
        if offset <= i < offset + n:
            assert_equal(bytes[i], expected.as_bytes()[i - offset])
        else:
            assert_equal(bytes[i], UInt8(198))
    var parsed, consumed = parse_integer[dtype, 8](Span(bytes)[offset:], base)
    assert_equal(x, parsed)
    assert_equal(consumed, n)
    var before = bytes.copy()
    with assert_raises(error=IntegerTextError.buffer_too_small(n)):
        _ = format_integer[width, upper](
            x, Span(bytes)[offset : offset + n - 1], base
        )
    assert_equal(bytes, before)


def _bounds[dtype: DType]() raises:
    comptime T = Scalar[dtype]
    for base in range(2, 37):
        for v in [T.min, T.max, T(0), T(1)]:
            _case[1, False](v, base, 0)
            _case[8, True](v, base, base % 8)


def test_all_types() raises:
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


def test_all_byte_values_and_radices() raises:
    for i in range(256):
        for base in range(2, 37):
            _case[16, False](UInt8(i), base, i % 13)
            _case[16, True](Int8(i), base, i % 13)


def test_words_and_padding() raises:
    var state = UInt64(119)
    for base in range(2, 37):
        for j in range(36):
            state = state * 6364136223846793005 + 1442695040888963407
            _case[8, False](Int64(state), base, j)
            _case[16, False](state, base, j)
            _case[32, True](state, base, j)


def test_stdlib_output_and_exact_fit() raises:
    for x in [Int64.min, Int64(-1), Int64(0), Int64(9), Int64(10), Int64.max]:
        var reference = String(x)
        var bytes = List[UInt8](length=reference.byte_length(), fill=0)
        var n = format_integer(x, Span(bytes))
        assert_equal(n, reference.byte_length())
        assert_equal(String(unsafe_from_utf8=Span(bytes)), reference)
    for i in range(65):
        var x = UInt64.max if i == 64 else (UInt64(1) << UInt64(i)) - 1
        var data = List[UInt8](length=64, fill=0)
        var n = format_integer[8](x, Span(data), 16)
        assert_equal(String(unsafe_from_utf8=Span(data)[:n]), hex(x, prefix=""))


def test_invalid_base_and_short_buffer_do_not_write() raises:
    var bytes = List[UInt8](length=68, fill=222)
    var snapshot = bytes.copy()
    for base in [Int.min, -1, 0, 1, 37, Int.max]:
        with assert_raises(error=IntegerTextError.invalid_base()):
            _ = format_integer[8](Int64.min, Span(bytes)[2:], base)
        assert_equal(bytes, snapshot)
    for n in range(65):
        with assert_raises(error=IntegerTextError.buffer_too_small(65)):
            _ = format_integer[16](Int64.min, Span(bytes)[1 : 1 + n], 2)
        assert_equal(bytes, snapshot)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
