"""Tagged priorities for an independent unsorted-list model."""
from datastructures import AddressablePairingHeap, PairingHandle
from std.testing import assert_equal

comptime Row = Tuple[Int, Int]


def earlier(a: Row, b: Row) -> Bool:
    return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


comptime Jobs = AddressablePairingHeap[Row, earlier]
comptime Key = PairingHandle[Row]


def check(heap: Jobs, values: List[Optional[Int]]) raises:
    var count = 0
    var best = -1
    for i in range(len(values)):
        if values[i]:
            count += 1
            if best < 0 or values[i].value() < values[best].value():
                best = i
    assert_equal(len(heap), count)
    if count:
        assert_equal(heap.peek()[1], best)
        assert_equal(heap.peek()[0], values[best].value())


def load(
    mut a: Jobs,
    mut b: Jobs,
    mut keys: List[Key],
    mut values: List[Optional[Int]],
    n: Int,
) raises:
    for i in range(n):
        var p = (i * 37 + 7) % 31
        if i % 3 == 0:
            keys.append(a.push((p, i)))
        else:
            keys.append(b.push((p, i)))
        values.append(p)
