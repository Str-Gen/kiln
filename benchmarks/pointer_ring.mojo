"""Unique ring ownership, recycling, whole transfers and rotation."""
from std.benchmark import keep
from std.collections.deque import Deque
from std.memory import OwnedPointer
from std.testing import assert_equal
from datastructures import PointerCircularBuffer
from value_timing import header, measure


def _ring(n: Int, spare: Int = 0) raises -> PointerCircularBuffer[Int]:
    var x = PointerCircularBuffer[Int](n + spare)
    for i in range(n):
        _ = x.append(OwnedPointer(i))
    return x^


def _run(n: Int) raises:
    var full = _ring(n)
    var partial = _ring(n, 3)
    var source = _ring(n)
    var target = PointerCircularBuffer[Int](n)
    var recycled = _ring(n)
    var original = _ring(n)
    var deque = Deque[OwnedPointer[Int]](capacity=n + 3)
    for i in range(n):
        deque.append(OwnedPointer(i))
    var shift = n // 3

    def build() raises {n} -> UInt64:
        var x = _ring(n)
        keep(x)
        return UInt64(x[n - 1])

    def rotate_full() raises {mut full, shift} -> UInt64:
        full.rotate(shift)
        keep(full)
        return UInt64(full[0])

    def rotate_partial() raises {mut partial, shift} -> UInt64:
        partial.rotate(shift)
        keep(partial)
        return UInt64(partial[0])

    def standard() raises {mut deque, shift} -> UInt64:
        deque.rotate(shift)
        keep(deque)
        return UInt64(deque[0][])

    def clone() raises {original, n} -> UInt64:
        var y = original.clone()
        keep(y)
        return UInt64(y[n - 1])

    def transfer() raises {mut source, mut target, n} -> UInt64:
        _ = target.transfer(source, n)
        keep(target)
        var v = target[n - 1]
        _ = source.transfer(target, n)
        keep(source)
        return UInt64(v + source[n - 1])

    def prefix() raises {mut source, mut target, n} -> UInt64:
        var k = n // 2
        _ = target.transfer(source, k)
        keep(target)
        var v = target[k - 1]
        _ = source.transferleft(target, k)
        keep(source)
        return UInt64(v + source[n - 1])

    def recycle() raises {mut recycled, n} -> UInt64:
        var extra = OwnedPointer(n)
        for _ in range(n + 1):
            var old = recycled.append(extra^)
            extra = old.take()
        keep(recycled)
        return UInt64(extra[] + recycled[n - 1])

    assert_equal(transfer(), UInt64(2 * (n - 1)))
    assert_equal(prefix(), UInt64(n // 2 + n - 2))
    assert_equal(recycle(), UInt64(2 * n - 1))
    var reps = max(2, 4096 // n)
    var rotations = max(16, 131072 // n)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, build, repetitions=reps)
        measure(1, n, 1, sample, rotate_full, repetitions=65536)
        measure(2, n, 1, sample, rotate_partial, repetitions=rotations)
        measure(2, n, -1, sample, standard, repetitions=rotations)
        measure(3, n, 1, sample, clone, repetitions=reps)
        measure(4, n, 1, sample, transfer, repetitions=65536)
        measure(5, n, 1, sample, recycle, repetitions=reps)
        measure(6, n, 1, sample, prefix, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        _run(n)
