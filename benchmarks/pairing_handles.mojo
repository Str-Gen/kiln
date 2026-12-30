"""Two-pass pairing heap lifecycle, node transfers and checked operations."""
from std.benchmark import keep
from std.collections.binary_heap import BinaryHeap
from std.testing import assert_equal
from datastructures import AddressablePairingHeap, PairingHandle
from value_timing import header, measure


def _higher(a: Int, b: Int) -> Bool:
    return a > b


def _id(a: Int) -> Int:
    return a


def _item(i: Int) -> Int:
    return (i * 17 + 3) % 97


comptime Heap = AddressablePairingHeap[Int, _higher]


def _pinned(n: Int) raises:
    def build() raises {n} -> UInt64:
        var q = BinaryHeap[Int]()
        for i in range(n):
            q.push(_item(i))
        keep(q)
        return UInt64(q.peek() + len(q))

    def drain() raises {n} -> UInt64:
        var q = BinaryHeap[Int]()
        for i in range(n):
            q.push(_item(i))
        var total = UInt64(0)
        while len(q):
            total += UInt64(q.pop())
        return total

    var reps = max(1, 4096 // n)
    for sample in range(-2, 7):
        measure(0, n, -1, sample, build, repetitions=reps)
        measure(6, n, -1, sample, drain, repetitions=reps)


def _run(n: Int) raises:
    var q = Heap()
    var b = Heap()
    var keys = List[PairingHandle[Int]](capacity=n)
    var expected = UInt64(0)
    for i in range(n):
        var value = _item(i)
        expected += UInt64(value)
        if i % 2:
            keys.append(b.push(value))
        else:
            keys.append(q.push(value))
    q.meld(b)
    var key = keys[n - 1].copy()

    def build() raises {n} -> UInt64:
        var x = Heap()
        for i in range(n):
            _ = x.push(_item(i))
        keep(x)
        return UInt64(x.peek() + len(x))

    def transfer() raises {mut q, mut b} -> UInt64:
        b.meld(q)
        keep(b)
        var a = b.peek()
        q.meld(b)
        keep(q)
        return UInt64(a + q.peek())

    def meld() raises {mut q, mut b} -> UInt64:
        _ = b.push(1000)
        q.meld(b)
        keep(q)
        return UInt64(q.pop())

    def reads() raises {q, keys} -> UInt64:
        var total = UInt64(0)
        for k in keys:
            total += UInt64(q.read(k, _id))
        return total

    def change() raises {mut q, key} -> UInt64:
        var old = q.update(key, 1000)
        keep(q)
        var high = q.update(key, old)
        keep(q)
        return UInt64(high + old)

    def replace() raises {mut q, mut key} -> UInt64:
        var old = q.erase(key)
        key = q.push(old)
        keep(q)
        return UInt64(old + q.peek())

    def drain() raises {n} -> UInt64:
        var x = Heap()
        for i in range(n):
            _ = x.push(_item(i))
        var total = UInt64(0)
        while len(x):
            total += UInt64(x.pop())
        return total

    assert_equal(reads(), expected)
    assert_equal(drain(), expected)
    var reps = max(1, 4096 // n)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, build, repetitions=reps)
        measure(1, n, 1, sample, transfer, repetitions=4096)
        measure(2, n, 1, sample, meld, repetitions=1024)
        measure(3, n, 1, sample, reads, repetitions=reps)
        measure(4, n, 1, sample, change, repetitions=1024)
        measure(6, n, 1, sample, drain, repetitions=reps)
    # This operation invalidates the final saved handle. Keep it separate.
    for sample in range(-2, 7):
        measure(5, n, 1, sample, replace, repetitions=1024)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        _pinned(n)
        _run(n)
