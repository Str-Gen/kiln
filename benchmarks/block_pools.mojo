"""Block growth, reverse release, object moves and interned lookups."""
from std.benchmark import keep
from datastructures import (
    ChunkPool,
    ObjectPool,
    PoolKey,
    SlotArena,
    SlotKey,
    Flyweight,
    FlyweightFactory,
)
from value_timing import header, measure


def _run(n: Int) raises:
    def chunks() raises {n} -> UInt64:
        var pool = ChunkPool[16]()
        var keys = List[PoolKey](capacity=n)
        var sum = UInt64(0)
        for i in range(n):
            var key = pool.acquire(1 + i % 4)
            var bytes = pool.view(key)
            bytes[0] = UInt8(17 * i)
            bytes[len(bytes) - 1] = UInt8(5 * i + 2)
            keep(bytes)
            keys.append(key^)
        for i in range(n - 1, -1, -1):
            var bytes = pool.view(keys[i])
            sum += UInt64(bytes[0]) + UInt64(bytes[len(bytes) - 1])
            pool.release(keys[i])
        _ = pool.release_empty()
        return sum

    def objects() raises {n} -> UInt64:
        var pool = ObjectPool[Int]()
        var keys = List[PoolKey](capacity=n)
        var sum = UInt64(0)
        for i in range(n):
            keys.append(pool.insert(i * 17))
        for i in range(n):
            pool[keys[i]] += 5
        for i in range(n - 1, -1, -1):
            sum += UInt64(pool.remove(keys[i]))
        return sum

    def arena() raises {n} -> UInt64:
        var pool = SlotArena[Int]()
        var keys = List[SlotKey](capacity=n)
        var sum = UInt64(0)
        for i in range(n):
            keys.append(pool.insert(i * 17))
        for i in range(n):
            pool[keys[i]] += 5
        for i in range(n - 1, -1, -1):
            sum += UInt64(pool.remove(keys[i]))
        return sum

    var factory = FlyweightFactory[Int]()
    var tracked = FlyweightFactory[Int, True]()
    var pinned = List[Flyweight[Int]](capacity=127)
    for i in range(127):
        _ = factory.intern(i)
        pinned.append(tracked.intern(i))

    def hits() raises {mut factory, n} -> UInt64:
        var total = UInt64(0)
        for i in range(n):
            var key = factory.intern(i * 17 % 127)
            total += UInt64(key.value())
        return total

    def weak_hits() raises {mut tracked, n} -> UInt64:
        var total = UInt64(0)
        for i in range(n):
            var key = tracked.intern(i * 17 % 127)
            total += UInt64(key.value())
        return total

    for j in range(-2, 7):
        measure(0, n, 1, j, chunks)
        measure(1, n, 1, j, objects)
        measure(2, n, 1, j, arena)
        measure(3, n, 1, j, hits)
        measure(4, n, 1, j, weak_hits)
    keep(pinned)


def main() raises:
    header()
    for n in [7, 257, 1027]:
        _run(n)
