from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from std.collections import ImmSpan
from datastructures import (
    IntegerField,
    BooleanField,
    RealField,
    TrimmedField,
    FieldConverter,
    FieldError,
)


@fieldwise_init
struct _Flag(Copyable, FieldConverter, Movable):
    comptime Output = String
    var on: String
    var off: String

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> String:
        if BooleanField().convert(data):
            return self.on.copy()
        return self.off.copy()


def test_fallback_is_lazy() raises:
    var calls = 0

    def missing() {mut calls} -> Int32:
        calls += 1
        return -9

    var reader = IntegerField[.int32]()
    assert_equal(reader.value_or_else(StringSpan("0").as_bytes(), missing), 0)
    assert_equal(calls, 0)
    assert_equal(reader.value_or_else(StringSpan("x").as_bytes(), missing), -9)
    assert_equal(calls, 1)
    assert_equal(reader.value_or(StringSpan("5x").as_bytes(), -7), -7)
    assert_equal(reader.value_or(StringSpan("5").as_bytes(), -7), 5)


def test_offsets_and_trim() raises:
    var reader = TrimmedField(IntegerField[.int8]())
    assert_equal(
        reader.convert(StringSpan("\t\r  -75\n\x0b\x0c").as_bytes()), -75
    )
    with assert_raises(error=FieldError.invalid_syntax(3)):
        _ = reader.convert(StringSpan("   ").as_bytes())
    with assert_raises(error=FieldError.invalid_syntax(3)):
        _ = reader.convert(StringSpan("  +x ").as_bytes())
    with assert_raises(error=FieldError.trailing_bytes(4)):
        _ = reader.convert(StringSpan("  11 2 ").as_bytes())
    with assert_raises(error=FieldError.out_of_range(5)):
        _ = reader.convert(StringSpan("  128 ").as_bytes())
    assert_equal(
        TrimmedField(RealField()).convert(StringSpan(" -.5 ").as_bytes()), -0.5
    )
    assert_false(RealField().try_convert(StringSpan(" -.5 ").as_bytes()))


def test_output_owns_storage() raises:
    var policy = _Flag("enabled", "disabled")
    var label = TrimmedField(policy.copy()).convert(
        StringSpan(" +1 ").as_bytes()
    )
    policy.on = "new"
    assert_equal(label, "enabled")
    assert_equal(
        policy.try_convert(StringSpan("0").as_bytes()).value(), "disabled"
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
