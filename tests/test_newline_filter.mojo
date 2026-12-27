from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import NewlineFilter, LineEnding, ByteStreamError
from byte_stream_model import model, sample, shifted


def convert[
    w: Int
](
    src: ImmSpan[UInt8, _], target: LineEnding, at: Int, space: Int
) raises -> List[UInt8]:
    var f = NewlineFilter(target)
    var output = List[UInt8]()
    var dst = List[UInt8](length=space + 2, fill=254)
    var buf = MutSpan(dst)[1 : space + 1]
    var pos = 0
    for end in [at, len(src)]:
        var empty = f.feed[w](src[pos:pos], buf)
        output.extend(buf[: empty.written])
        while pos < end:
            var got = f.feed[w](src[pos:end], buf)
            assert_true(got.read + got.written > 0)
            assert_true(got.read <= end - pos and got.written <= space)
            output.extend(buf[: got.written])
            pos += got.read
    while not f.closed():
        var m = f.finish(buf)
        assert_true(f.closed() or m > 0)
        output.extend(buf[:m])
    assert_equal(dst[0], 254)
    assert_equal(dst[space + 1], 254)
    return output^


def test_all_boundaries_and_small_capacities() raises:
    for target in [LineEnding.lf, LineEnding.cr, LineEnding.crlf]:
        var total = 1
        for n in range(6):
            for code in range(total):
                var data = sample(code, n)
                var (expected, _, _, _) = model(data, target)
                for split in range(n + 1):
                    assert_equal(convert[1](data, target, split, 1), expected)
                    assert_equal(convert[16](data, target, split, 3), expected)
            total *= 3


def test_shifted_and_tail_groups() raises:
    var owner = shifted()
    var bytes = ImmSpan(owner)[1 : len(owner) - 1]
    for ending in [LineEnding.lf, LineEnding.cr, LineEnding.crlf]:
        var (expected, _, _, _) = model(bytes, ending)
        for split in range(len(bytes) + 1):
            comptime for w in [1, 8, 16, 32, 64]:
                assert_equal(convert[w](bytes, ending, split, 89), expected)


def test_dangling_break_retry_and_closed() raises:
    var buf = List[UInt8](length=1, fill=210)
    var dst = MutSpan(buf)
    var bytes = StringSpan("\r").as_bytes()
    var f = NewlineFilter(LineEnding.crlf)
    assert_equal(f.feed(bytes, dst[:0]).read, 0)
    assert_equal(f.feed(bytes, dst).read, 1)
    assert_equal(buf[0], 210)
    var copy = f.copy()
    assert_equal(f.finish(dst[:0]), 0)
    assert_false(f.closed())
    var errors = 0
    try:
        _ = f.feed(bytes, dst)
    except err:
        assert_equal(err, ByteStreamError.closed())
        errors += 1
    assert_equal(f.finish(dst), 1)
    assert_equal(buf[0], 13)
    assert_false(f.closed())
    assert_equal(f.finish(dst), 1)
    assert_equal(buf[0], 10)
    assert_true(f.closed())
    try:
        _ = f.finish(dst)
    except err:
        assert_equal(err, ByteStreamError.closed())
        errors += 1
    try:
        _ = NewlineFilter(LineEnding.eof)
    except err:
        assert_equal(err, ByteStreamError.invalid_ending())
        errors += 1
    assert_equal(errors, 3)
    var consumed = copy.feed(StringSpan("\n").as_bytes(), dst)
    assert_equal(consumed.read, 1)
    assert_equal(consumed.written, 1)
    assert_equal(copy.finish(dst), 1)
    assert_true(copy.closed())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
