from std.memory import Alignment, Layout, alloc, dealloc, ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import AlignedBuffer, AlignmentError
from lifetime_probe import LifetimeProbe


def test_layout_and_contents() raises:
    def make(i: Int) -> Int:
        return i * i

    comptime for k in range(6):
        comptime a = (8, 16, 32, 64, 256, 4096)[k]
        for n in [0, 1, 7, 1025]:
            var b = AlignedBuffer[Int, a](n, init_with=make)
            var stdbuf = alloc(
                Layout[Int, alignment=Alignment.of_bytes[a]()](length=n)
            )
            var refrow = stdbuf.storage().unsafe_init_with(
                lambda (i: Int): i * i
            )
            var residue = Int(refrow.unsafe_ptr()) % a
            var plain = List[Int]()
            for i in range(n):
                plain.append(refrow[i])
            dealloc(stdbuf^)
            assert_equal(len(b), n)
            assert_equal(len(b.span()), n)
            if n:
                assert_equal(Int(b.span().unsafe_ptr()) % a, residue)
                assert_equal(residue, 0)
            for i in range(n):
                assert_equal(b.span()[i], plain[i])
            if n:
                b.span()[n - 1] = -7
                var address = Int(b.span().unsafe_ptr())
                var moved = b^
                assert_equal(Int(moved.span().unsafe_ptr()), address)
                assert_equal(moved.span()[n - 1], -7)


def test_partial_initialization_and_move_only_cleanup() raises:
    for stop in range(18):
        var d = ArcPointer(List[Int](length=17, fill=0))
        var m = ArcPointer(0)
        var calls = 0

        def make(i: Int) raises {stop, d, m, mut calls} -> LifetimeProbe:
            calls += 1
            if i == stop:
                raise Error("stop")
            return LifetimeProbe(i, d, m)

        if stop < 17:
            with assert_raises(contains="stop"):
                _ = AlignedBuffer[LifetimeProbe, 128](17, try_init_with=make)
            assert_equal(calls, stop + 1)
        else:
            var b = AlignedBuffer[LifetimeProbe, 128](17, try_init_with=make)
            var moved = b^
            assert_equal(calls, 17)
            for i in range(17):
                assert_equal(moved.span()[i].id, i)
                assert_equal(d[][i], 0)
            _ = moved^
        for i in range(17):
            assert_equal(d[][i], Int(i < stop))


def test_negative_and_byte_overflow() raises:
    var calls = 0

    def make(i: Int) {mut calls} -> Int:
        calls += 1
        return i

    with assert_raises(error=AlignmentError.negative):
        _ = AlignedBuffer[Int, 64](-1, init_with=make)
    with assert_raises(error=AlignmentError.overflow):
        _ = AlignedBuffer[Int, 64](Int.max, init_with=make)
    assert_equal(calls, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
