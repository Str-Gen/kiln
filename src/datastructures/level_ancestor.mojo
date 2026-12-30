"""Constant-time level ancestors in a static forest. See docs/level-ancestor.md."""

from std.bit import bit_width, pop_count
from std.collections import ImmSpan
from std.sys import size_of
from .tree_queries import RootedForest


struct LevelAncestor(Copyable, Movable, Sized):
    """Own a forest and answer kth ancestor queries in O(1) worst case.

    O(n+1) worst-case build, storage and copy. Jumps exist for one vertex in
    64 and at most 63 levels. Roots have parent -1. No recursion or escaped
    views.
    """

    comptime _WIDTH = 64
    var _forest: RootedForest
    # All vertices below are heavy-first preorder positions. Bit j of
    # _open[i] marks entry j of i's block as an ancestor of i, or i itself.
    var _open: List[UInt64]
    # Each long path from its top down, after as many ancestors of the top as
    # the path has vertices, or all of them. _slot is the place on the path.
    var _ladders: List[Int]
    var _slot: List[Int]
    # The ancestor of each block's first entry at each power of two.
    var _jumps: List[Int]
    var _levels: Int

    def __init__(out self, parents: List[Int]) raises:
        """Borrow List input with the same contract as the span overload."""
        self = Self(Span(parents))

    def __init__(out self, parents: ImmSpan[Int, _]) raises:
        """Validate and copy a parent forest in O(n+1). Empty input is valid.

        Reject cycles, invalid IDs and unrepresentable storage.
        """
        var n = len(parents)
        if n > Int.max // size_of[List[Int]]() // 2:
            raise Error("level ancestor index is too large")
        self._forest = RootedForest(parents)
        var above = List[Int](capacity=n)
        var depths = List[Int](capacity=n)
        var deepest = 0
        for v in self._forest._vertices:
            var p = parents[v]
            above.append(-1 if p == -1 else self._forest._position[p])
            depths.append(self._forest._depth[v])
            deepest = max(deepest, self._forest._depth[v])
        self._open = _open_ancestors[Self._WIDTH](depths)
        self._slot = List[Int](length=n, fill=0)
        self._ladders = _long_path_ladders(above, depths, self._slot)
        self._levels = Int(bit_width(deepest))
        self._jumps = List[Int](capacity=(n // Self._WIDTH + 1) * self._levels)
        for start in range(0, n, Self._WIDTH):
            var at = above[start]
            for level in range(self._levels):
                if level:
                    # at has at least step levels below it, so its ladder
                    # reaches step levels up.
                    var step = 1 << (level - 1)
                    if 2 * step > depths[start]:
                        at = -1
                    else:
                        at = self._ladders[self._slot[at] - step]
                self._jumps.append(at)

    def __len__(self) -> Int:
        """Read the number of vertices in O(1)."""
        return len(self._forest)

    def depth(self, vertex: Int) raises -> Int:
        """Return depth in edges in O(1). Invalid IDs raise."""
        return self._forest.depth(vertex)

    def ancestor(self, vertex: Int, distance: Int) raises -> Optional[Int]:
        """Return the ancestor distance edges above vertex in O(1).

        Zero returns vertex. Invalid vertex or negative distance raises;
        beyond the root returns None.
        """
        self._forest._check(vertex)
        if distance < 0:
            raise Error("negative ancestor distance")
        var depth = self._forest._depth[vertex]
        if distance > depth:
            return None
        var position = self._forest._position[vertex]
        var block = position // Self._WIDTH
        var start = block * Self._WIDTH
        var open = self._open[position]
        var inside = Int(pop_count(open))
        if distance < inside:
            var offset = _select(open, inside - 1 - distance)
            return self._forest._vertices[start + offset]
        # The target lies before the block, so it is also above the first
        # entry of the block.
        var first = self._forest._vertices[start]
        var rest = self._forest._depth[first] - (depth - distance)
        var level = Int(bit_width(rest)) - 1
        var middle = self._jumps[block * self._levels + level]
        rest -= 1 << level
        return self._forest._vertices[self._ladders[self._slot[middle] - rest]]

    def ancestor_at_depth(
        self, vertex: Int, depth: Int
    ) raises -> Optional[Int]:
        """Return the ancestor of vertex at a depth counted from its root, O(1).

        The depth of vertex itself returns vertex. Invalid vertex or negative
        depth raises; a depth below vertex returns None.
        """
        var own = self._forest.depth(vertex)
        if depth < 0:
            raise Error("negative ancestor depth")
        if depth > own:
            return None
        return self.ancestor(vertex, own - depth)


def _select(var word: UInt64, var rank: Int) -> Int:
    # Position of the set bit with rank set bits below it. Six halvings.
    var position = 0
    var width = 32
    while width:
        var low = word & ((UInt64(1) << UInt64(width)) - 1)
        var count = Int(pop_count(low))
        if rank >= count:
            rank -= count
            word >>= UInt64(width)
            position += width
        width //= 2
    return position


def _open_ancestors[width: Int](depths: List[Int]) -> List[UInt64]:
    # The ancestor of i at depth d is the last entry up to i of depth d.
    # Keep the entries of the block that are above all later ones.
    # Each entry is pushed once and popped at most once.
    var result = List[UInt64](capacity=len(depths))
    var stack = Array[Int, width](fill=0)
    var size = 0
    var open = UInt64(0)
    for i in range(len(depths)):
        var offset = i % width
        if offset == 0:
            size = 0
            open = 0
        while size and depths[i] <= depths[i - offset + stack[size - 1]]:
            size -= 1
            open ^= UInt64(1) << UInt64(stack[size])
        stack[size] = offset
        size += 1
        open |= UInt64(1) << UInt64(offset)
        result.append(open)
    return result^


def _long_path_ladders(
    above: List[Int], depths: List[Int], mut slot: List[Int]
) -> List[Int]:
    # Continue every path into a child of greatest height.
    var n = len(above)
    var height = List[Int](length=n, fill=1)
    var next = List[Int](length=n, fill=-1)
    for i in range(n - 1, -1, -1):
        var p = above[i]
        if p != -1 and height[i] + 1 > height[p]:
            height[p] = height[i] + 1
            next[p] = i
    # Paths have n entries in total, and extensions at most n more.
    var ladders = List[Int](capacity=2 * n)
    for top in range(n):
        if above[top] != -1 and next[above[top]] == top:
            continue
        var extra = min(height[top], depths[top])
        var base = len(ladders)
        ladders.resize(base + extra, -1)
        var i = top
        for k in range(extra - 1, -1, -1):
            i = above[i]
            ladders[base + k] = i
        i = top
        while i != -1:
            slot[i] = len(ladders)
            ladders.append(i)
            i = next[i]
    return ladders^
