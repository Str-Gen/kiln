"""All capacity relations, direction, overflow and owner lifetimes."""
from std.collections.deque import Deque
from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import PointerCircularBuffer, PointerContainerError
from lifetime_probe import LifetimeProbe


def _case[left: Bool](a: Int, b: Int, n: Int, m: Int, k: Int) raises:
    var x = PointerCircularBuffer[Int](a)
    var y = PointerCircularBuffer[Int](b)
    var source = Deque[Int]()
    var dest = Deque[Int]()
    var addresses = List[Int]()
    for i in range(n + m):
        var owner = OwnedPointer(i)
        addresses.append(Int(owner.ptr()))
        if i < n:
            _ = x.appendleft(owner^)
            source.appendleft(i)
        else:
            _ = y.appendleft(owner^)
            dest.appendleft(i)
    var start = Int(x._items._storage.unsafe_ptr())
    var removed = y.transferleft(x, k) if left else y.transfer(x, k)
    if n == k and m == 0 and a == b and n:
        assert_equal(Int(y._items._storage.unsafe_ptr()), start)
    for _ in range(k):
        if left:
            dest.appendleft(source.pop())
        else:
            dest.append(source.popleft())
    assert_equal(len(removed), max(0, len(dest) - b))
    for j in range(len(removed)):
        var v = dest.pop() if left else dest.popleft()
        assert_equal(removed[j], v)
        assert_equal(Int(Pointer(to=removed[j])), addresses[v])
    assert_equal(x.capacity(), a)
    assert_equal(y.capacity(), b)
    assert_equal(len(x), len(source))
    assert_equal(len(y), len(dest))
    for j in range(len(x)):
        assert_equal(x[j], source[j])
        assert_equal(Int(Pointer(to=x[j])), addresses[source[j]])
    for j in range(len(y)):
        assert_equal(y[j], dest[j])
        assert_equal(Int(Pointer(to=y[j])), addresses[dest[j]])


def test_all_sizes() raises:
    for a in range(8):
        for b in range(8):
            for n in range(a + 1):
                for m in range(b + 1):
                    for k in range(n + 1):
                        _case[False](a, b, n, m, k)
                        _case[True](a, b, n, m, k)


def test_failure_and_returned_owners() raises:
    var source = PointerCircularBuffer[LifetimeProbe](7)
    var dest = PointerCircularBuffer[LifetimeProbe](3)
    var drops = ArcPointer(List[Int](length=10, fill=0))
    var moves = ArcPointer(0)
    for i in range(10):
        var p = OwnedPointer(LifetimeProbe(i, drops, moves))
        if i < 7:
            _ = source.append(p^)
        else:
            _ = dest.append(p^)
    for k in [Int.min, -1, 8, Int.max]:
        with assert_raises(error=PointerContainerError.invalid_range):
            _ = dest.transfer(source, k)
        with assert_raises(error=PointerContainerError.invalid_range):
            _ = dest.transferleft(source, k)
    assert_equal(len(source), 7)
    assert_equal(len(dest), 3)
    var before = moves[]
    var old = dest.transfer(source, 6)
    assert_equal(moves[], before)
    assert_equal(old[0].id, 7)
    assert_equal(old[5].id, 2)
    assert_equal(drops[], List[Int](length=10, fill=0))
    _ = dest^
    _ = source^
    assert_equal(drops[], [0, 0, 0, 1, 1, 1, 1, 0, 0, 0])
    _ = old^
    assert_equal(drops[], List[Int](length=10, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
