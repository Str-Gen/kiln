from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import AlignedArena, AlignmentError


def test_partial_reset_and_reuse() raises:
    var arena = AlignedArena[64](39)
    assert_equal(arena.reserve(7, 1), 0)
    arena.span()[2] = 55
    var at = arena.reserve(23, 16)
    assert_equal(at, 16)
    for i in range(7, 39):
        arena.span()[i] = 90
    with assert_raises(error=AlignmentError.no_space):
        _ = arena.reserve(1, 1)
    assert_equal(arena.remaining(), 0)
    arena.rewind(7)
    assert_equal(arena.reserve(12, 8), 8)
    assert_equal(arena.span()[2], 55)
    for i in range(7, 20):
        assert_equal(arena.span()[i], 0)
    assert_equal(arena.reserve(0, 32), 32)
    assert_equal(len(arena), 32)
    arena.rewind(0)
    assert_equal(arena.remaining(), 39)


def test_mixed_trace_and_exhaustion() raises:
    var arena = AlignedArena[16](521)
    var base = Int(arena.span().unsafe_ptr())
    var used = 0
    var s = UInt64(20261227)
    for i in range(10001):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = 1 << Int(s % 10)
        var n = Int((s >> 17) % 74)
        var at = used
        while (base + at) % a:
            at += 1
        if s >> 60 < 3:
            used = Int((s >> 19) % UInt64(used + 1))
            arena.rewind(used)
        elif at + n <= 521:
            assert_equal(arena.reserve(n, a), at)
            used = at + n
            for j in range(at, used):
                assert_equal(arena.span()[j], 0)
                arena.span()[j] = UInt8(i)
        else:
            with assert_raises(error=AlignmentError.no_space):
                _ = arena.reserve(n, a)
        assert_equal(len(arena), used)
        assert_equal(len(arena.span()), used)
        assert_equal(arena.remaining(), 521 - used)


def test_invalid_requests_preserve_state() raises:
    var arena = AlignedArena[32](0)
    assert_equal(arena.reserve(0, 1), 0)
    with assert_raises(error=AlignmentError.no_space):
        _ = arena.reserve(1, 1)
    with assert_raises(error=AlignmentError.negative):
        _ = arena.reserve(-1, 1)
    with assert_raises(error=AlignmentError.invalid_alignment):
        _ = arena.reserve(0, 3)
    with assert_raises(error=AlignmentError.invalid_mark):
        arena.rewind(-1)
    with assert_raises(error=AlignmentError.invalid_mark):
        arena.rewind(1)
    assert_equal(len(arena), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
