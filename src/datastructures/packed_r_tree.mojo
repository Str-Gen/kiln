"""Bottom-up spatial packing. See docs/blue1/packed_r_tree.md."""
from .r_tree import Box, RTree, SpatialRecord, _Entry


@fieldwise_init
struct _Key(Copyable, Movable):
    var x: Float64
    var index: Int


def _less(a: _Key, b: _Key) -> Bool:
    return a.x < b.x


def packed_r_tree[
    capacity: Int, T: Copyable & Deinitable, D: Int
](boxes: List[Box[D]], values: List[T]) raises -> RTree[T, D, capacity]:
    var tree = RTree[T, D, capacity]()
    var n = len(boxes)
    if n != len(values):
        raise Error("box and value counts differ")
    if n == 0:
        return tree^
    var keys = List[_Key](capacity=n)
    for i in range(n):
        boxes[i].validate()
        keys.append(_Key(boxes[i].low[0], i))
    sort[stable=True](keys, _less)
    var level = 0
    var start = 0
    var count = n
    while True:
        var groups = 1 + (count - 1) // capacity
        var next_start = len(tree._nodes)
        var offset = 0
        for g in range(groups):
            var node = tree._allocate(level)
            var size = count // groups + Int(g < count % groups)
            for _ in range(size):
                if level == 0:
                    var i = keys[offset].index
                    var r = SpatialRecord[T, D](
                        i, boxes[i].copy(), values[i].copy()
                    )
                    tree._nodes[node].entries.append(
                        _Entry[T, D](boxes[i].copy(), -1, r^)
                    )
                else:
                    var branch = tree._branch(start + offset)
                    tree._nodes[node].entries.append(branch^)
                offset += 1
        if groups == 1:
            tree._root = next_start
            break
        start = next_start
        count = groups
        level += 1
    tree._next_id = n
    tree._size = n
    return tree^
