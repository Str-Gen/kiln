"""Streaming text boundaries, absolute offsets and independent models."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures import (
    UTF8Validator,
    TextStreamError,
)


def _pinned(data: ImmSpan[UInt8, _]) -> Tuple[Int, Int]:
    try:
        var text = StringSpan(from_utf8=data)
        return (len(data), text.count_codepoints())
    except e:
        return (e.valid_up_to(), -1)


def _all_splits(data: ImmSpan[UInt8, _]) raises:
    var (prefix, count) = _pinned(data)
    for cut in range(len(data) + 1):
        var check = UTF8Validator()
        var success = True
        try:
            check.feed(data[:cut])
            check.feed(data[:0])
            check.feed(data[cut:])
            check.finish()
        except:
            success = False
        assert_equal(success, count >= 0)
        assert_equal(check.valid_up_to(), prefix)
        assert_true(check.consumed() - prefix <= 3)
        if success:
            assert_equal(check.scalar_count(), count)


def test_utf8_complete_and_split() raises:
    var valid = String("a\0é世😀\u0301\U0010ffff")
    _all_splits(StringSpan(valid).as_bytes())
    var data = List[UInt8](length=2, fill=0)
    for first in range(256):
        data[0] = UInt8(first)
        _all_splits(data[:1])
        for second in range(256):
            data[1] = UInt8(second)
            _all_splits(data)
    for first in range(192, 256):
        for second in [0, 127, 128, 143, 144, 159, 160, 191, 192, 255]:
            var seq: List[UInt8] = [
                97,
                UInt8(first),
                UInt8(second),
                128,
                128,
                90,
            ]
            for n in range(2, 7):
                _all_splits(seq[:n])
    for n in [15, 16, 31, 32, 63, 64, 127]:
        var long = List[UInt8](length=n, fill=97)
        long.extend([240, 144, 128, 128])
        _all_splits(long)
        long[n + 3] = 255
        _all_splits(long)


def test_utf8_failure_offsets_and_reset() raises:
    var data: List[UInt8] = [0, 240, 144, 128, 128, 237, 160, 128]
    for cut in range(len(data) + 1):
        var validator = UTF8Validator()
        with assert_raises(error=TextStreamError.invalid_utf8(6)):
            validator.feed(data[:cut])
            validator.feed(data[cut:])
        assert_equal(validator.scalar_count(), 2)
        assert_equal(validator.valid_up_to(), 5)
        assert_equal(validator.consumed(), 6)
        with assert_raises(error=TextStreamError.closed()):
            validator.finish()
        validator.reset()
        validator.feed(data[:4])
        var snapshot = validator.copy()
        with assert_raises(error=TextStreamError.truncated_utf8(4)):
            validator.finish()
        assert_equal(validator.valid_up_to(), 1)
        snapshot.feed(data[4:5])
        snapshot.finish()
        assert_equal(snapshot.scalar_count(), 2)
        with assert_raises(error=TextStreamError.closed()):
            snapshot.feed(data[:0])
    var near = UTF8Validator(start=Int.max - 1)
    with assert_raises(error=TextStreamError.offset_overflow()):
        near.feed(data[:2])
    assert_equal(near.consumed(), Int.max - 1)
    near.feed(data[:1])
    near.finish()
    assert_equal(near.valid_up_to(), Int.max)
    with assert_raises(error=TextStreamError.negative_offset()):
        _ = UTF8Validator(start=-1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
