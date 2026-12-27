from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    ByteSource,
    ByteSink,
    NewlineFilter,
    LineEnding,
    ByteStreamError,
    copy_bytes,
    tee_bytes,
    copy_filtered,
)
from byte_stream_model import model, shifted


def test_synchronized_prefix_and_retry() raises:
    var input = StringSpan("abcd").as_bytes()
    for a in range(7):
        for b in range(7):
            var x = List[UInt8](length=a + 2, fill=31)
            var y = List[UInt8](length=b + 2, fill=53)
            var src = ByteSource(input)
            var first = ByteSink(MutSpan(x)[1 : a + 1])
            var second = ByteSink(MutSpan(y)[1 : b + 1])
            var n = min(a, b, len(input))
            var done = False
            try:
                var got = tee_bytes(src, first, second, block=3)
                done = got.read == n and got.written == n
            except err:
                assert_equal(err, ByteStreamError.no_progress(n, n))
            assert_equal(done, n == len(input))
            assert_equal(first.position(), n)
            assert_equal(second.position(), n)
            assert_equal(src.position(), n)
            for i in range(len(x)):
                assert_equal(
                    x[i], input[i - 1] if 0 < i and i <= n else UInt8(31)
                )
            for i in range(len(y)):
                assert_equal(
                    y[i], input[i - 1] if 0 < i and i <= n else UInt8(53)
                )
            var rest = List[UInt8](length=4 - n, fill=0)
            var tail = ByteSink(MutSpan(rest))
            assert_equal(copy_bytes(src, tail).read, 4 - n)
            assert_equal(ImmSpan(rest), input[n:])


def test_partial_filter_and_tee_validation() raises:
    var data = shifted()
    for ending in [LineEnding.lf, LineEnding.cr, LineEnding.crlf]:
        var (answer, _, _, _) = model(data, ending)
        for block in [1, 3, 7, 9, 16, 128]:
            for space in [1, 2, 3, 31, 128, 999]:
                var src = ByteSource(ImmSpan(data))
                var f = NewlineFilter(ending)
                var output = List[UInt8]()
                while not f.closed():
                    var buf = List[UInt8](length=space, fill=0)
                    var dst = ByteSink(MutSpan(buf))
                    var start = src.position()
                    var ok: Bool
                    try:
                        var result = copy_filtered(src, dst, f, block=block)
                        ok = (
                            result.read == src.position() - start
                            and result.written == dst.position()
                            and f.closed()
                        )
                    except err:
                        assert_equal(
                            err,
                            ByteStreamError.no_progress(
                                src.position() - start, dst.position()
                            ),
                        )
                        assert_equal(dst.remaining(), 0)
                        ok = True
                    assert_true(ok)
                    output.extend(ImmSpan(buf)[: dst.position()])
                assert_equal(output, answer)
                assert_equal(src.remaining(), 0)


def test_empty_and_no_progress() raises:
    var buf = List[UInt8]()
    var dst = ByteSink(MutSpan(buf))
    var s = ByteSource(StringSpan("x").as_bytes())
    var errors = 0
    try:
        _ = copy_bytes(s, dst, block=0)
    except err:
        assert_equal(err, ByteStreamError.invalid_block())
        errors += 1
    try:
        _ = copy_bytes(s, dst)
    except err:
        assert_equal(err, ByteStreamError.no_progress(0, 0))
        errors += 1
    assert_equal(errors, 2)
    assert_equal(s.position(), 0)
    s.seek(1)
    assert_equal(copy_bytes(s, dst).written, 0)
    var f = NewlineFilter(LineEnding.lf)
    assert_equal(copy_filtered(s, dst, f).written, 0)
    assert_true(f.closed())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
