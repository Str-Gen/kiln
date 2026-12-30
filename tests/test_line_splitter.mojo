"""One line per pull, offsets in original bytes, independent copies."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import LineSplitter, LineRecord, LineEnding, ByteStreamError
from line_filter_model import sample, split


def _check[
    w: Int
](x: ImmSpan[UInt8, _], cut: Int, expected: List[LineRecord]) raises:
    var reader = LineSplitter[w]()
    var at = 0
    var k = 0
    for end in [cut, len(x)]:
        assert_equal(reader.feed(x[at:at]), 0)
        while at < end:
            var used = reader.feed(x[at:end])
            assert_true(0 < used <= end - at)
            at += used
            assert_equal(reader.consumed(), at)
            if reader.ready():
                assert_equal(reader.feed(x[at:end]), 0)
                var line = reader.current()
                assert_equal(line.start, expected[k].start)
                assert_equal(line.ending, LineEnding.lf)
                assert_equal(line.data, ImmSpan(expected[k].data))
                assert_equal(at, line.start + len(line.data) + 1)
                reader.advance()
                k += 1
    reader.finish()
    reader.finish()
    if reader.ready():
        var last = reader.current()
        assert_equal(last.ending, LineEnding.eof)
        assert_equal(last.start, expected[k].start)
        assert_equal(last.data, ImmSpan(expected[k].data))
        reader.advance()
        k += 1
    assert_true(reader.closed())
    assert_equal(k, len(expected))


def test_all_two_chunk_splits() raises:
    for n in range(6):
        for bits in range(4**n):
            var data = sample(bits, n)
            var x = ImmSpan(data)[1 : n + 1]
            var model = split(x)
            for i in range(n + 1):
                _check[1](x, i, model)
                _check[16](x, i, model)


def test_lanes_and_offsets() raises:
    var raw = List[UInt8](length=653, fill=250)
    for n in range(270):
        var i = n % 64 + 1
        raw[i + n] = 10
        raw[i + n + 1] = 10
        var x = ImmSpan(raw)[i : i + 2 * n + 2]
        var expected = split(x)
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            _check[w](x, n // 3, expected)
        raw[i + n] = 250
        raw[i + n + 1] = 250


def test_pinned_splitlines() raises:
    for s in ["", "\n", "a\n\n", "b\n☀", "☀\nπ\n"]:
        var data = s.as_bytes()
        var model = split(data)
        var ref_lines = s.splitlines()
        assert_equal(len(model), len(ref_lines))
        for i in range(len(model)):
            assert_equal(ImmSpan(model[i].data), ref_lines[i].as_bytes())
        _check[8](data, 1 if len(data) else 0, model)


def test_snapshots_and_seal() raises:
    var lines = LineSplitter(start=7)
    with assert_raises(error=ByteStreamError.no_line()):
        _ = lines.current()
    with assert_raises(error=ByteStreamError.no_line()):
        lines.advance()
    var raw: List[UInt8] = [97, 98]
    assert_equal(lines.feed(raw), 2)
    raw.clear()
    var saved = lines.copy()
    assert_equal(lines.feed("\nc".as_bytes()), 1)
    var owned = lines.current().owned()
    assert_equal(owned.start, 7)
    lines.finish()
    assert_true(not lines.closed())
    assert_equal(lines.current().ending, LineEnding.lf)
    lines.advance()
    assert_true(lines.closed())
    with assert_raises(error=ByteStreamError.closed()):
        _ = lines.feed("".as_bytes())
    lines.reset()
    assert_equal(lines.consumed(), 0)
    assert_equal(owned.data, [UInt8(97), 98])
    assert_equal(saved.feed("c".as_bytes()), 1)
    saved.finish()
    assert_equal(saved.current().data, StringSpan("abc").as_bytes())


def test_overflow() raises:
    with assert_raises(error=ByteStreamError.negative_count()):
        _ = LineSplitter(start=-1)
    var lines = LineSplitter(start=Int.max - 1)
    with assert_raises(error=ByteStreamError.overflow()):
        _ = lines.feed("ab".as_bytes())
    assert_equal(lines.feed("\nx".as_bytes()), 1)
    assert_equal(lines.current().start, Int.max - 1)
    lines.advance()
    with assert_raises(error=ByteStreamError.overflow()):
        _ = lines.feed("x".as_bytes())
    lines.finish()
    assert_true(lines.closed())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
