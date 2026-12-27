from std.os import abort
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import (
    ByteRange,
    split_bytes,
    FieldError,
    ColumnError,
    FieldConverter,
    IntegerField,
    RealField,
    BooleanField,
    TrimmedField,
    convert_column,
    require_column,
)


@fieldwise_init
struct _Unreachable(FieldConverter):
    comptime Output = Int

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> Int:
        abort("invalid column must reject ranges before conversion")


def test_range_check_precedes_read() raises:
    var bytes = StringSpan("abc").as_bytes()
    for bad in [
        ByteRange(-1, 0),
        ByteRange(1, 0),
        ByteRange(0, 4),
        ByteRange(Int.min, Int.max),
    ]:
        var fields = [ByteRange(0, 2), bad, ByteRange(-1, 1)]
        with assert_raises(error=ColumnError.invalid_range(1)):
            _ = convert_column(bytes, fields, _Unreachable())
        with assert_raises(error=ColumnError.invalid_range(1)):
            _ = require_column(bytes, fields, _Unreachable())


def test_order_and_failure() raises:
    var row = String("2, +7 ,x,,10,1,0")
    var fields = split_bytes(row.as_bytes(), 44)
    var reader = TrimmedField(IntegerField[.int32]())
    var results = convert_column(row.as_bytes(), fields, reader)
    assert_equal(len(results), 7)
    with assert_raises(
        error=ColumnError.conversion(2, FieldError.invalid_syntax(0))
    ):
        _ = require_column(row.as_bytes(), fields, reader)
    var numeric = require_column(
        row.as_bytes(), ImmSpan(fields)[4:], RealField()
    )
    assert_equal(numeric[0], 10)
    var flags = convert_column(
        row.as_bytes(), ImmSpan(fields)[4:], BooleanField()
    )
    assert_false(flags[0])
    assert_equal(flags[1].value(), True)
    assert_equal(flags[2].value(), False)
    fields.clear()
    row = "changed"
    assert_equal(row.byte_length(), 7)
    assert_equal(results[0].value(), 2)
    assert_equal(results[1].value(), 7)
    assert_false(results[2])
    assert_false(results[3])
    assert_equal(results[4].value(), 10)


def test_shifted_overlaps_and_empty() raises:
    var text = StringSpan("@12345!").as_bytes()[1:6]
    var specs = [
        ByteRange(-1, 0),
        ByteRange(2, 5),
        ByteRange(0, 1),
        ByteRange(2, 5),
        ByteRange(0, 5),
        ByteRange(5, 5),
    ]
    var reader = IntegerField[.int64]()
    var ranges = ImmSpan(specs)[1:]
    for n in range(len(ranges) + 1):
        var out = convert_column(text, ranges[:n], reader)
        assert_equal(len(out), n)
        for i in range(n):
            var r = ranges[i]
            var ref_value = reader.try_convert(text[r.start : r.stop])
            assert_equal(Bool(out[i]), Bool(ref_value))
            if ref_value:
                assert_equal(out[i].value(), ref_value.value())
        if n < len(ranges):
            var checked = require_column(text, ranges[:n], reader)
            for i in range(n):
                assert_equal(checked[i], out[i].value())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
