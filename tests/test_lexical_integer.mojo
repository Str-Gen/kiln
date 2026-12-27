from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import IntegerField, BooleanField, FieldError
from integer_text_model import spelling


def test_signs_and_bounds() raises:
    comptime for dtype in [
        DType.int8,
        DType.int16,
        DType.int32,
        DType.int64,
        DType.uint8,
        DType.uint16,
        DType.uint32,
        DType.uint64,
    ]:
        comptime T = Scalar[dtype]
        for n in [T.min, T(0), T(1), T.max]:
            var digits = spelling(n, 10)
            var field = (
                String("@") + (String("") if n < 0 else String("+")) + digits
            )
            var overflow = digits + "0"
            comptime for w in [1, 8, 16, 32]:
                var reader = IntegerField[dtype, w]()
                assert_equal(reader.convert(field.as_bytes()[1:]), n)
                if n != 0 and (n == T.max or n == T.min):
                    with assert_raises(
                        error=FieldError.out_of_range(overflow.byte_length())
                    ):
                        _ = reader.convert(overflow.as_bytes())
        comptime if not dtype.is_signed():
            assert_equal(
                IntegerField[dtype]().convert(StringSpan("-1").as_bytes()),
                T.max,
            )
            var neg = String("-") + spelling(T.max, 10)
            assert_equal(IntegerField[dtype]().convert(neg.as_bytes()), T(1))


def test_decimal_model_and_whole_input() raises:
    var signed = IntegerField[.int8]()
    var unsigned = IntegerField[.uint8]()
    for n in range(-400, 401):
        var text = String(t"{n}")
        var a = signed.try_convert(text.as_bytes())
        var b = unsigned.try_convert(text.as_bytes())
        assert_equal(Bool(a), n >= -128 and n <= 127)
        assert_equal(Bool(b), abs(n) <= 255)
        if a:
            assert_equal(Int(a.value()), n)
        if b:
            assert_equal(Int(b.value()), (n + 256) % 256)
        assert_equal(
            IntegerField[.int64]().convert(text.as_bytes()), Int64(atol(text))
        )
    for bad in [
        "",
        "+",
        "--1",
        "+-1",
        "++1",
        "-+1",
        "-",
        " 2",
        "2 ",
        "2.0",
        "1e2",
        "0xff",
        "1\x00",
        "\x001",
        "1_0",
    ]:
        assert_false(signed.try_convert(bad.as_bytes()))
    with assert_raises(error=FieldError.trailing_bytes(4)):
        _ = signed.convert(StringSpan("+025x").as_bytes())
    with assert_raises(error=FieldError.invalid_syntax(1)):
        _ = signed.convert(StringSpan("--5").as_bytes())


def test_boolean_grammar() raises:
    var reader = BooleanField()
    for prefix in ["", "+", "-"]:
        var padding = String("")
        for _ in range(75):
            for i in range(10):
                var text = String(prefix) + padding + String(t"{i}")
                var out = reader.try_convert(text.as_bytes())
                var ok = i == 0 or (i == 1 and prefix != "-")
                assert_equal(Bool(out), ok)
                if out:
                    assert_equal(out.value(), i == 1)
            padding += "0"
    for bad in [
        "true",
        "false",
        "-1",
        "1 ",
        "+",
        "-",
        "",
        "10",
        "+-0",
        "++1",
        "1\x00",
        " 1",
    ]:
        assert_false(reader.try_convert(bad.as_bytes()))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
