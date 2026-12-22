"""Streaming text boundaries, absolute offsets and independent models."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures import (
    LineReader,
    LineRecord,
    LineEnding,
    UTF8Index,
    utf8_to_utf16,
    utf16_to_utf8,
    TranscodeStatus,
    TranscodeResult,
    UnicodePolicy,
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


def _progress(
    actual: TranscodeResult, next: Int, written: Int, status: TranscodeStatus
) raises:
    assert_equal(actual.next, next)
    assert_equal(actual.written, written)
    assert_equal(actual.status, status)


def test_transcode_every_scalar() raises:
    var units = List[UInt16](length=2, fill=0)
    var bytes = List[UInt8](length=4, fill=0)
    for cp in range(0x110000):
        if 0xD800 <= cp and cp <= 0xDFFF:
            continue
        var text = chr(cp)
        var source = StringSpan(text).as_bytes()
        var width = 1 if cp < 0x10000 else 2
        _progress(
            utf8_to_utf16(source, Span(units)),
            len(source),
            width,
            TranscodeStatus.complete,
        )
        if width == 1:
            assert_equal(Int(units[0]), cp)
        else:
            assert_equal(Int(units[0]), 0xD800 + (cp - 0x10000) // 1024)
            assert_equal(Int(units[1]), 0xDC00 + cp % 1024)
        _progress(
            utf16_to_utf8(units[:width], Span(bytes)),
            width,
            len(source),
            TranscodeStatus.complete,
        )
        for i in range(len(source)):
            assert_equal(bytes[i], source[i])


def test_transcode_bounded_output() raises:
    var text = String("a😀\0é世")
    var data = StringSpan(text).as_bytes()
    var units: List[UInt16] = [97, 0xD83D, 0xDE00, 0, 233, 0x4E16]
    var utf8_ends: List[Int] = [0, 1, 5, 6, 8, 11]
    var utf16_ends: List[Int] = [0, 1, 3, 4, 5, 6]
    for cap in range(7):
        var dst = List[UInt16](length=8, fill=65535)
        var plan = utf8_to_utf16(data, dst[1 : 1 + cap])
        var k = 0
        while k < 5 and utf16_ends[k + 1] <= cap:
            k += 1
        _progress(
            plan,
            utf8_ends[k],
            utf16_ends[k],
            TranscodeStatus.complete if k == 5 else TranscodeStatus.output_full,
        )
        assert_equal(dst[0], UInt16(65535))
        for i in range(1 + plan.written, len(dst)):
            assert_equal(dst[i], UInt16(65535))
        var rest = utf8_to_utf16(data, dst[1 + plan.written : 7], plan.next)
        _progress(rest, len(data), 6 - plan.written, TranscodeStatus.complete)
        for i in range(6):
            assert_equal(dst[1 + i], units[i])
    for cap in range(12):
        var dst = List[UInt8](length=13, fill=255)
        var plan = utf16_to_utf8(units, dst[1 : 1 + cap])
        var k = 0
        while k < 5 and utf8_ends[k + 1] <= cap:
            k += 1
        _progress(
            plan,
            utf16_ends[k],
            utf8_ends[k],
            TranscodeStatus.complete if k == 5 else TranscodeStatus.output_full,
        )
        assert_equal(dst[0], UInt8(255))
        for i in range(1 + plan.written, len(dst)):
            assert_equal(dst[i], UInt8(255))
        var rest = utf16_to_utf8(units, dst[1 + plan.written : 12], plan.next)
        _progress(rest, 6, 11 - plan.written, TranscodeStatus.complete)
        for i in range(11):
            assert_equal(dst[1 + i], data[i])


def test_transcode_surrogates_and_replacement() raises:
    var units: List[UInt16] = [97, 0xD800, 98, 0xDC00, 0xDFFF, 0xD800]
    var bytes = List[UInt8](length=18, fill=255)
    _progress(
        utf16_to_utf8(units, Span(bytes)), 1, 1, TranscodeStatus.invalid_input
    )
    assert_equal(bytes[1], UInt8(255))
    _progress(
        utf16_to_utf8(units, bytes[:3], 0, UnicodePolicy.replace),
        1,
        1,
        TranscodeStatus.output_full,
    )
    var result = utf16_to_utf8(units, Span(bytes), 0, UnicodePolicy.replace)
    assert_equal(String(from_utf8=bytes[: result.written]), "a�b���")
    var raw: List[UInt8] = [97, 237, 160, 128, 226, 130, 98, 240, 144]
    var output = List[UInt16](length=12, fill=999)
    _progress(
        utf8_to_utf16(raw, Span(output)), 1, 1, TranscodeStatus.invalid_input
    )
    assert_equal(output[1], UInt16(999))
    var expected: List[UInt16] = [97, 65533, 65533, 65533, 65533, 98, 65533]
    var repaired = utf8_to_utf16(raw, Span(output), 0, UnicodePolicy.replace)
    _progress(repaired, len(raw), len(expected), TranscodeStatus.complete)
    for i in range(len(expected)):
        assert_equal(output[i], expected[i])
    with assert_raises(error=TextStreamError.invalid_start()):
        _ = utf8_to_utf16(raw, Span(output), -1)
    with assert_raises(error=TextStreamError.invalid_start()):
        _ = utf16_to_utf8(units, Span(bytes), 7)


def test_sampled_offsets() raises:
    var text = String("a\0\u0301\U0010ffff")
    var state = UInt64(20261222)
    for i in range(513):
        state = state * 6364136223846793005 + 1442695040888963407
        var cp = Int(state >> 32) % 0x110000
        if 0xD800 <= cp and cp < 0xE000:
            cp = 0xE000
        if i % 7 == 0:
            cp %= 128
        elif i % 7 == 1:
            cp %= 2048
        text.write(chr(cp))
    var span = StringSpan(text)
    for stride in [1, 2, 7, 32, 63, 512, Int.max]:
        var data = List[UInt8]()
        data.extend(span.as_bytes())
        var index = UTF8Index(data, stride)
        data.clear()
        assert_equal(len(index), span.count_codepoints())
        assert_equal(index.sample_count(), 1 + (len(index) - 1) // stride)
        var at = 0
        var k = 0
        for cp in span.codepoints():
            assert_equal(index.byte_offset(k), at)
            assert_equal(index.scalar(k), cp.to_u32())
            var piece = span[codepoint=k]
            assert_equal(piece.byte_length(), index.byte_offset(k + 1) - at)
            at += piece.byte_length()
            k += 1
        assert_equal(index.byte_offset(k), span.byte_length())
        assert_equal(String(from_utf8=index.bytes()), text)
        var copied = index.copy()
        assert_equal(copied.scalar(k - 1), index.scalar(k - 1))


def test_sampled_invalid() raises:
    var data = List[UInt8]()
    var index = UTF8Index(data)
    assert_equal(index.byte_offset(0), 0)
    assert_equal(index.sample_count(), 0)
    with assert_raises(error=TextStreamError.out_of_bounds()):
        _ = index.scalar(0)
    with assert_raises(error=TextStreamError.out_of_bounds()):
        _ = index.byte_offset(-1)
    with assert_raises(error=TextStreamError.out_of_bounds()):
        _ = index.byte_offset(Int.max)
    with assert_raises(error=TextStreamError.invalid_stride()):
        _ = UTF8Index(data, 0)
    data.extend([97, 98, 240, 144, 128])
    with assert_raises(error=TextStreamError.truncated_utf8(5)):
        _ = UTF8Index(data)
    data.append(127)
    with assert_raises(error=TextStreamError.invalid_utf8(5)):
        _ = UTF8Index(data)
    for c in range(128, 256):
        data[2] = UInt8(c)
        var (_, count) = _pinned(data)
        var accepted = True
        try:
            _ = UTF8Index(data, 3)
        except:
            accepted = False
        assert_equal(accepted, count >= 0)


def _check_lines(data: ImmSpan[UInt8, _]) raises:
    # Reference uses lookahead in the complete input, with no pending state.
    var expected = List[LineRecord]()
    var start = 0
    var i = 0
    while i < len(data):
        if data[i] != 10 and data[i] != 13:
            i += 1
            continue
        var body = List[UInt8]()
        body.extend(data[start:i])
        var ending = LineEnding.lf if data[i] == 10 else LineEnding.cr
        i += 1
        if ending == LineEnding.cr and i < len(data) and data[i] == 10:
            ending = LineEnding.crlf
            i += 1
        expected.append(LineRecord(start, body^, ending))
        start = i
    var tail = List[UInt8]()
    tail.extend(data[start:])
    expected.append(LineRecord(start, tail^, LineEnding.eof))
    for cut in range(len(data) + 1):
        var got = List[LineRecord]()

        def collect(line: LineRecord) {mut got}:
            got.append(line.copy())

        var reader = LineReader()
        reader.feed(data[:cut], collect)
        reader.feed(data[:0], collect)
        reader.feed(data[cut:], collect)
        reader.finish(collect)
        assert_equal(reader.consumed(), len(data))
        assert_equal(len(got), len(expected))
        for j in range(len(got)):
            assert_equal(got[j].start, expected[j].start)
            assert_equal(got[j].ending, expected[j].ending)
            assert_equal(got[j].data, expected[j].data)


def test_line_reader_splits() raises:
    var symbols: List[UInt8] = [97, 13, 10]
    var count = 1
    for n in range(8):
        for word in range(count):
            var data = List[UInt8]()
            var v = word
            for _ in range(n):
                data.append(symbols[v % 3])
                v //= 3
            _check_lines(data)
        count *= 3
    var raw: List[UInt8] = [255, 0, 13, 13, 10, 10, 0, 128, 13]
    _check_lines(raw)
    var text = String("café\r\n\rβ\nγ\r\r\nend")
    var span = StringSpan(text)
    var saved = List[LineRecord]()

    def collect(line: LineRecord) {mut saved}:
        saved.append(line.copy())

    var reader = LineReader()
    for i in range(span.byte_length()):
        reader.feed(span.as_bytes()[i : i + 1], collect)
    reader.finish(collect)
    var pinned = span.splitlines()
    assert_equal(len(saved), len(pinned))
    for j in range(len(saved)):
        assert_equal(String(from_utf8=saved[j].data[:]), String(pinned[j]))


def test_line_reader_ownership_and_offsets() raises:
    var reader = LineReader(start=Int.max - 3)
    var data: List[UInt8] = [65, 13, 10, 66]
    var saved = List[LineRecord]()

    def save(line: LineRecord) {mut saved}:
        saved.append(line.copy())

    reader.feed(data[:2], save)
    assert_equal(len(saved), 0)
    data[0] = 70
    var other = reader.copy()
    with assert_raises(error=TextStreamError.offset_overflow()):
        reader.feed(data[2:], save)
    assert_equal(len(saved), 0)
    assert_equal(reader.consumed(), Int.max - 1)
    reader.feed(data[2:3], save)
    reader.finish(save)
    assert_equal(len(saved), 2)
    assert_equal(saved[0].start, Int.max - 3)
    assert_equal(saved[0].data[0], UInt8(65))
    assert_equal(saved[0].ending, LineEnding.crlf)
    assert_equal(saved[1].ending, LineEnding.eof)
    assert_equal(saved[1].start, Int.max)
    with assert_raises(error=TextStreamError.closed()):
        reader.finish(save)
    with assert_raises(error=TextStreamError.closed()):
        reader.feed(data[:0], save)
    other.finish(save)
    assert_equal(saved[2].ending, LineEnding.cr)
    assert_equal(saved[3].start, Int.max - 1)
    reader.reset()
    reader.finish(save)
    assert_equal(saved[4].start, 0)
    with assert_raises(error=TextStreamError.negative_offset()):
        _ = LineReader(start=-1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
