"""Bottom-up spatial packing. See docs/blue1/packed_r_tree.md."""
from std.sys import size_of
from .r_tree import Box, RTree, SpatialRecord, _Entry, _Node


@fieldwise_init
struct _Key(Copyable, Movable):
    var x: Float64
    var index: Int


def _less(a: _Key, b: _Key) -> Bool:
    return a.x < b.x


def _sort_slices(mut keys: List[_Key], groups: Int):
    # Assign whole balanced groups to slices, so no group can span two.
    var columns = 1
    while columns < 1 + (groups - 1) // columns:
        columns += 1
    var start = 0
    var first = 0
    for i in range(columns):
        first += groups // columns + Int(i < groups % columns)
        var stop = first * (len(keys) // groups) + min(
            first, len(keys) % groups
        )
        sort[stable=True](Span(keys)[start:stop], _less)
        start = stop


def packed_r_tree[
    capacity: Int, T: Copyable & Deinitable, D: Int
](boxes: List[Box[D]], values: List[T]) raises -> RTree[T, D, capacity]:
    """Pack in first-axis order. See docs/blue1/packed_r_tree.md.

    Copy valid boxes and payloads, assigning position IDs. Empty is
    valid. Reject unequal lengths, bad boxes and size overflow. O(1+
    nD+n log(n+1)) time plus copies, O(n+1) temporary keys.
    """
    return _pack[capacity, False](boxes, values)


def tiled_r_tree[
    capacity: Int, T: Copyable & Deinitable, D: Int
](boxes: List[Box[D]], values: List[T]) raises -> RTree[T, D, capacity]:
    """Pack by two lower coordinates at every level. Require D >= 2.

    Copy valid boxes and payloads, assigning position IDs. Empty is
    valid. Reject unequal lengths, bad boxes and size overflow. O(1+
    nD+n log(n+1)) time plus copies, O(n+1) temporary keys.
    """
    comptime assert D >= 2, "tiling requires at least two axes"
    return _pack[capacity, True](boxes, values)


def _pack[
    capacity: Int, tiled: Bool, T: Copyable & Deinitable, D: Int
](boxes: List[Box[D]], values: List[T]) raises -> RTree[T, D, capacity]:
    var tree = RTree[T, D, capacity]()
    var n = len(boxes)
    if n != len(values):
        raise Error("box and value counts differ")
    if n == 0:
        return tree^
    # Check exact node and maximum group counts. At very large sizes
    # reserve exactly to keep geometric growth within the byte limit.
    var slots = 0
    var widest = 0
    var remaining = n
    while True:
        var groups = 1 + (remaining - 1) // capacity
        widest = max(widest, 1 + (remaining - 1) // groups)
        remaining = groups
        slots += remaining
        if remaining == 1:
            break
    comptime max_nodes = Int.max // size_of[_Node[T, D]]()
    comptime max_slots = Int.max // size_of[_Entry[T, D]]()
    if slots > max_nodes or widest > max_slots:
        raise Error("packed tree size overflow")
    if slots > max_nodes // 2:
        tree._nodes.reserve(slots)
    var keys = List[_Key](capacity=n)
    for i in range(n):
        boxes[i].validate()
        keys.append(_Key(boxes[i].low[0], i))
    var level = 0
    var start = 0
    var count = n
    while True:
        var groups = 1 + (count - 1) // capacity
        comptime if tiled:
            if level:
                keys.clear()
                for i in range(start, start + count):
                    keys.append(_Key(tree._bounds(i).low[0], i))
            sort[stable=True](keys, _less)
            for j in range(len(keys)):
                ref key = keys[j]
                key.x = (
                    boxes[key.index].low[1] if level
                    == 0 else tree._bounds(key.index).low[1]
                )
            _sort_slices(keys, groups)
        else:
            if level == 0:
                sort[stable=True](keys, _less)
        var next_start = len(tree._nodes)
        var offset = 0
        for g in range(groups):
            var node = tree._allocate(level)
            var size = count // groups + Int(g < count % groups)
            if size > max_slots // 2:
                tree._nodes[node].entries.reserve(size)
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
                    var child: Int
                    comptime if tiled:
                        child = keys[offset].index
                    else:
                        child = start + offset
                    var branch = tree._branch(child)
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
    tree._index_all()
    return tree^
