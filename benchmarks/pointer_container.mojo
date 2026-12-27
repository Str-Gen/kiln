"""Time unique-owner creation, range transfer, cloning and key replacement."""
from std.benchmark import keep
from std.memory import OwnedPointer
from datastructures import PointerVector, PointerMap
from value_timing import header, measure


def duplicate(value: Int) raises -> OwnedPointer[Int]:
    return OwnedPointer(value)


def _run(n: Int) raises:
    var source = PointerVector[Int]()
    var target = PointerVector[Int]()
    var map = PointerMap[Int, Int]()
    var original = PointerVector[Int]()
    for i in range(n):
        source.adopt(OwnedPointer(i))
        original.adopt(OwnedPointer(i))
        _ = map.insert(i, OwnedPointer(i))
        if i % 4 == 0:
            target.adopt(OwnedPointer(-i))

    def build() raises {n} -> UInt64:
        var items = PointerVector[Int]()
        for i in range(n):
            items.adopt(OwnedPointer(i))
        keep(items)
        return UInt64(items[n - 1])

    def transfer() raises {mut source, mut target, n} -> UInt64:
        var first = n // 4
        var count = n // 2
        var pos = n // 8
        target.transfer(pos, source, first, first + count)
        keep(target)
        var v = target[pos + count - 1]
        source.transfer(first, target, pos, pos + count)
        keep(source)
        return UInt64(v)

    def clone() raises {original, n} -> UInt64:
        var copy = original.clone_with(duplicate)
        keep(copy)
        return UInt64(copy[n - 1])

    def exchange() raises {mut map, n} -> UInt64:
        var item = OwnedPointer(-1)
        for i in range(n):
            var old = map.replace(i, item^)
            item = old^
        var value = UInt64(item[])
        for i in range(n - 1, -1, -1):
            var old = map.replace(i, item^)
            item = old^
        keep(map)
        return value

    for j in range(-2, 7):
        measure(0, n, 1, j, build)
        measure(1, n, 1, j, transfer)
        measure(2, n, 1, j, clone)
        measure(3, n, 1, j, exchange)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
