"""Isolate sibling edits on fresh rows and detached subtree cloning."""

from std.benchmark import keep
from datastructures import PropertyTree
from value_timing import header, measure


def _consume(t: PropertyTree, count: Int) raises -> UInt64:
    keep(t)
    var r = t.root()
    var n = t.child_count(r)
    var h = UInt64(count) * 65599 + UInt64(n)
    if n:
        comptime for i in range(2):
            var text = t.value(t.child(r, i * (n - 1)))
            for b in text.as_bytes():
                h = h * 65599 + UInt64(b)
    return h


def _edit[
    mode: Int
](t: PropertyTree, name: String, n: Int, base: Int, reps: Int) raises:
    for sample in range(-2, 7):
        var rows = List[PropertyTree](length=reps, fill=t)
        var index = 0

        def run() raises {mut rows, mut index, name} -> UInt64:
            ref row = rows[index]
            index += 1
            var root = row.root()
            var count = 0
            comptime if mode == 0:
                row.reverse_children(root)
            elif mode == 1:
                row.sort_children(root)
            else:
                count = row.erase_children(root, name)
            return _consume(row, count)

        measure(base + mode, n, 1, sample, run, repetitions=reps)


def _case(n: Int, base: Int) raises:
    var reps = max(1, 768 // n)
    var prefix = String()
    if base:
        for _ in range(64):
            prefix.write("x")
    var name = String(prefix, 0)
    var tree = PropertyTree()
    var root = tree.root()
    for i in range(n):
        var row = tree.append(
            root, String(prefix, (7 * i) % 13), String(100000 + i)
        )
        _ = tree.append(row, "z", String(i))
    comptime for mode in range(3):
        _edit[mode](tree, name, n, base, reps)

    def clone() raises {tree, root} -> UInt64:
        var fresh = tree.clone_subtree(root)
        return _consume(fresh, 0)

    for sample in range(-2, 7):
        measure(base + 3, n, 1, sample, clone, repetitions=reps)


def main() raises:
    header()
    for n in [7, 31, 32, 65, 257, 4099]:
        _case(n, 0)
        _case(n, 10)
