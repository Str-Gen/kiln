from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import StreamCounter, ByteStreamError, LineEnding
from byte_stream_model import model, sample, shifted


def inspect[
    w: Int
](bytes: ImmSpan[UInt8, _], cut: Int, lf: Int, cr: Int, pair: Int) raises:
    var c = StreamCounter()
    c.feed[w](bytes[:cut])
    c.feed[w](bytes[:0])
    c.feed[w](bytes[cut:])
    var z = c.finish()
    var raw = 0
    for b in bytes:
        raw += Int(b == 10)
    assert_equal(z.characters, len(bytes))
    assert_equal(z.lines, raw)
    assert_equal(z.lf, lf)
    assert_equal(z.cr, cr)
    assert_equal(z.crlf, pair)
    assert_equal(z.mixed(), Int(lf > 0) + Int(cr > 0) + Int(pair > 0) > 1)
    assert_equal(
        z.final_newline,
        Bool(bytes)
        and (bytes[len(bytes) - 1] == 10 or bytes[len(bytes) - 1] == 13),
    )


def test_exhaustive_transitions() raises:
    var total = 1
    for n in range(7):
        for j in range(total):
            var data = sample(j, n)
            var (_, lf, cr, pair) = model(data, LineEnding.lf)
            for i in range(n + 1):
                inspect[1](data, i, lf, cr, pair)
                inspect[8](data, i, lf, cr, pair)
        total *= 3
    var owner = shifted()
    var b = ImmSpan(owner)[1 : len(owner) - 1]
    var (_, lf, cr, pair) = model(b, LineEnding.lf)
    for i in range(len(b) + 1):
        comptime for w in [1, 8, 16, 32, 64]:
            inspect[w](b, i, lf, cr, pair)


def test_overflow_is_atomic_and_pending_is_deferred() raises:
    var c = StreamCounter(characters=2, lines=Int.max)
    c.feed(StringSpan("\r").as_bytes())
    var saved = c.snapshot()
    assert_equal(saved.characters, 3)
    assert_equal(saved.cr, 0)
    var caught = 0
    try:
        c.feed(StringSpan("\n").as_bytes())
    except err:
        assert_equal(err, ByteStreamError.overflow())
        caught += 1
    assert_equal(c.finish().cr, 1)
    try:
        c.feed(StringSpan("").as_bytes())
    except err:
        assert_equal(err, ByteStreamError.closed())
        caught += 1
    try:
        _ = c.finish()
    except err:
        assert_equal(err, ByteStreamError.closed())
        caught += 1
    var d = StreamCounter(characters=Int.max - 1)
    try:
        d.feed(StringSpan("xx").as_bytes())
    except err:
        assert_equal(err, ByteStreamError.overflow())
        caught += 1
    d.feed(StringSpan("a").as_bytes())
    assert_equal(d.finish().characters, Int.max)
    try:
        _ = StreamCounter(lines=-2)
    except err:
        assert_equal(err, ByteStreamError.negative_count())
        caught += 1
    assert_equal(caught, 5)


def test_endings_at_lane_boundaries() raises:
    for size in [8, 16, 32, 64, 128]:
        for first in [UInt8(10), 13, 65]:
            for next in [UInt8(10), 13, 65]:
                var bytes = List[UInt8](length=size + 65, fill=97)
                bytes[size - 1] = first
                bytes[size] = next
                bytes[size + 63] = 13
                bytes[size + 64] = 10
                var (_, lf, cr, pair) = model(bytes, LineEnding.lf)
                comptime for w in [8, 16, 32, 64]:
                    inspect[w](bytes, 0, lf, cr, pair)
                    inspect[w](bytes, size, lf, cr, pair)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
