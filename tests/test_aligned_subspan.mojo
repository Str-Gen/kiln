from std.collections import Span, ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import aligned_subspan, AlignmentError


def read(bytes: ImmSpan[UInt8, _], a: Int) raises -> UInt8:
    return aligned_subspan(bytes, 1, a)[0]


def test_offsets_and_mutation() raises:
    var data = List[UInt8](length=520, fill=0)
    for shift in range(65):
        for log in range(9):
            var bytes = Span(data)[shift:]
            var a = 1 << log
            var start = Int(bytes.unsafe_ptr())
            var pad = (a - start % a) % a
            var result = aligned_subspan(bytes, 17, a)
            assert_equal(len(result), 17)
            assert_equal(Int(result.unsafe_ptr()), start + pad)
            result[0] = UInt8(shift + 1)
            assert_equal(data[shift + pad], UInt8(shift + 1))
            assert_equal(read(bytes, a), UInt8(shift + 1))
            assert_equal(len(aligned_subspan(bytes[: pad + 17], 17, a)), 17)
            with assert_raises(error=AlignmentError.no_space):
                _ = aligned_subspan(bytes[: pad + 16], 17, a)
            assert_equal(len(aligned_subspan(bytes[:pad], 0, a)), 0)
            if pad:
                with assert_raises(error=AlignmentError.no_space):
                    _ = aligned_subspan(bytes[: pad - 1], 0, a)


def test_range_checks() raises:
    var data = List[UInt8](length=5, fill=77)
    assert_equal(len(aligned_subspan(Span(data)[:0], 0, 1)), 0)
    with assert_raises(error=AlignmentError.no_space):
        _ = aligned_subspan(Span(data), Int.max, 64)
    with assert_raises(error=AlignmentError.negative):
        _ = aligned_subspan(Span(data), -1, 8)
    with assert_raises(error=AlignmentError.invalid_alignment):
        _ = aligned_subspan(Span(data), 1, 0)
    for byte in data:
        assert_equal(byte, 77)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
