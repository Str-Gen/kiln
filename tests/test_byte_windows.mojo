from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import ByteSource, ByteSink, SeekOrigin, ByteStreamError


def test_shifted_windows_and_lengths() raises:
    var model: List[UInt8] = [19, 8, 7, 6, 5, 4, 3, 2, 1, 0, 35]
    for n in range(10):
        for start in range(n + 1):
            for m in range(11):
                var src = ByteSource(ImmSpan(model)[1 : n + 1])
                var read = List[UInt8](length=m + 2, fill=222)
                var output = List[UInt8](length=n + 2, fill=233)
                var sink = ByteSink(MutSpan(output)[1 : n + 1])
                src.seek(start)
                sink.seek(start - n, SeekOrigin.end)
                var count = min(m, n - start)
                assert_equal(src.read(MutSpan(read)[1 : m + 1]), count)
                assert_equal(sink.write(ImmSpan(read)[1 : m + 1]), count)
                assert_equal(src.position(), start + count)
                assert_equal(sink.position(), start + count)
                assert_equal(src.remaining(), n - start - count)
                assert_equal(sink.remaining(), n - start - count)
                var expected = List[UInt8](length=n + 2, fill=233)
                MutSpan(expected)[start + 1 : start + 1 + count].copy_from(
                    ImmSpan(model)[start + 1 : start + 1 + count]
                )
                assert_equal(output, expected)
                for j in range(len(read)):
                    if j == 0 or j > count:
                        assert_equal(read[j], 222)
                    else:
                        assert_equal(read[j], model[start + j])
                if start + count == n:
                    assert_equal(src.read(MutSpan(read)), 0)
                    assert_equal(sink.write(model), 0)


def test_seeks_check_before_moving() raises:
    var data = List[UInt8](length=7, fill=9)
    var other = data.copy()
    var input = ByteSource(ImmSpan(data))
    var sink = ByteSink(MutSpan(other))
    input.seek(4)
    sink.seek(4)
    input.seek(-1, SeekOrigin.current)
    sink.seek(-1, SeekOrigin.current)
    var saved = input.copy()
    for origin in [SeekOrigin.start, SeekOrigin.current, SeekOrigin.end]:
        for offset in [Int.min, -8, 8, Int.max]:
            var caught = 0
            try:
                input.seek(offset, origin)
            except err:
                assert_equal(err, ByteStreamError.invalid_seek())
                caught += 1
            try:
                sink.seek(offset, origin)
            except err:
                assert_equal(err, ByteStreamError.invalid_seek())
                caught += 1
            assert_equal(caught, 2)
            assert_equal(input.position(), 3)
            assert_equal(sink.position(), 3)
    input.seek(0)
    assert_equal(saved.position(), 3)
    assert_equal(other, data)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
