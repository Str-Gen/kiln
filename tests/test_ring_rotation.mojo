"""Signed shifts, arbitrary physical heads, exact move counts and stable owners."""
from std.collections.deque import Deque
from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal
from datastructures import CircularBuffer, PointerCircularBuffer
from lifetime_probe import LifetimeProbe


def _right(k: Int, n: Int) -> Int:
    if n == 0:
        return 0
    if k >= 0:
        return k % n
    return n - 1 - (-(k + 1)) % n


def _check(cap: Int, n: Int, head: Int) raises:
    var values = CircularBuffer[Int](cap)
    var owners = PointerCircularBuffer[Int](cap)
    var addresses = List[Int]()
    var model = Deque[Int]()
    for _ in range(head):
        _ = values.append(-1)
        _ = owners.append(OwnedPointer(-1))
        _ = values.popleft()
        _ = owners.popleft()
    for i in range(n):
        var p = OwnedPointer(i)
        addresses.append(Int(p.ptr()))
        _ = owners.append(p^)
        _ = values.append(i)
        model.append(i)
    var storage = Int(values._storage.unsafe_ptr())
    var first = 0
    for k in [
        0,
        1,
        -1,
        2,
        -3,
        n,
        -n,
        n + 2,
        -n - 2,
        Int.min,
        Int.max,
        Int.min + 1,
        19,
    ]:
        var r = _right(k, n)
        if n:
            first = (first + n - r) % n
            model.rotate(r if k >= 0 else r - n)
        if k == 1:
            values.rotate()
            owners.rotate()
        else:
            values.rotate(k)
            owners.rotate(k)
        assert_equal(len(values), n)
        assert_equal(len(owners), n)
        assert_equal(Int(values._storage.unsafe_ptr()), storage)
        for i in range(n):
            var expected = (first + i) % n
            assert_equal(values[i], expected)
            assert_equal(owners[i], expected)
            assert_equal(owners[i], model[i])
            assert_equal(Int(Pointer(to=owners[i])), addresses[expected])
    for i in range(n):
        assert_equal(values.popleft(), model[i])
        assert_equal(owners.pop()[], model[n - 1 - i])


def test_heads_lengths_and_signed_extremes() raises:
    for c in range(17):
        for n in range(c + 1):
            for head in range(max(1, c)):
                _check(c, n, head)


def test_one_move_per_shifted_value() raises:
    for c in [17, 18, 31, 37]:
        var counts = ArcPointer(List[Int](length=17, fill=0))
        var moves = ArcPointer(0)
        var values = CircularBuffer[LifetimeProbe](c)
        for i in range(17):
            _ = values.appendleft(LifetimeProbe(i, counts, moves))
        for k in range(-38, 39):
            var before = moves[]
            var r = _right(k, 17)
            values.rotate(k)
            assert_equal(moves[] - before, 0 if c == 17 else min(r, 17 - r))
        assert_equal(counts[], List[Int](length=17, fill=0))
        _ = values^
        assert_equal(counts[], List[Int](length=17, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
