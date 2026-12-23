"""Thresholded Levenshtein lookup over radix edges. See docs/blue1/approximate_keys.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .radix_map import RadixMap


@fieldwise_init
struct ApproximateKey(Copyable, Movable):
    """Independent byte key and its exact unit-cost Levenshtein distance."""

    var key: List[UInt8]
    var distance: Int


@fieldwise_init
struct ApproximateLookup(Copyable, Movable):
    """Detached lexicographic matches and traversal counts, all zero if empty map.
    """

    var matches: List[ApproximateKey]
    var visited_bytes: Int
    var pruned_subtrees: Int


struct _Row(Movable):
    var first: Int
    var cells: List[Int]
    var minimum: Int

    def __init__(out self, width: Int):
        self.first = 0
        self.cells = List[Int](capacity=width)
        self.minimum = 0

    def get(self, j: Int, cap: Int) -> Int:
        if j < self.first or j - self.first >= len(self.cells):
            return cap
        return self.cells[j - self.first]


@fieldwise_init
struct _Frame(Movable):
    var child: Int
    var depth: Int
    var row: _Row


def _inc(x: Int, cap: Int) -> Int:
    return x + 1 if x < cap else cap


def _advance(
    prev: _Row,
    depth: Int,
    byte: UInt8,
    query: ImmSpan[UInt8, _],
    k: Int,
    cap: Int,
    mut row: _Row,
):
    var m = len(query)
    row.cells.clear()
    row.minimum = cap
    row.first = max(0, depth - k)
    var last = m if depth >= m or k >= m - depth else depth + k
    var left = cap
    for j in range(row.first, last + 1):
        var value = depth
        if j:
            var diag = prev.get(j - 1, cap)
            if byte != query[j - 1]:
                diag = _inc(diag, cap)
            value = min(diag, _inc(min(left, prev.get(j, cap)), cap))
        row.cells.append(value)
        row.minimum = min(row.minimum, value)
        left = value


def _space[T: Movable & Deinitable](mut a: List[T]) raises:
    comptime limit = Int.max // size_of[T]()
    if len(a) == limit:
        raise Error("approximate lookup storage overflow")
    if len(a) == a.capacity():
        a.reserve(min(limit, max(1, 2 * len(a))))


def approximate_keys[
    T: Copyable & Deinitable
](t: RadixMap[T], query: List[UInt8], k: Int) raises -> ApproximateLookup:
    """Borrow a List as for Span. Negative thresholds raise."""
    return approximate_keys(t, Span(query), k)


def approximate_keys[
    T: Copyable & Deinitable
](t: RadixMap[T], query: ImmSpan[UInt8, _], k: Int) raises -> ApproximateLookup:
    """Return all keys within k unit edits, sorted by bytes. Empty keys count.

    Reject k < 0 and unrepresentable storage. For B visited bytes, W =
    min(query length + 1, 2k + 1) and H trie height, O((B+1)*W + output)
    time and O((H+1)*W) working space. The result owns all matching keys.
    """
    if k < 0:
        raise Error("negative edit threshold")
    var result = ApproximateLookup(List[ApproximateKey](), 0, 0)
    if not len(t):
        return result^
    var m = len(query)
    var band = m if k > m // 2 else 2 * k
    if band >= Int.max // size_of[Int]() or m == Int.max:
        raise Error("edit row too wide")
    var width = band + 1
    var cap = k + 1 if k < Int.max else Int.max
    var root = _Row(width)
    for j in range(min(m, k) + 1):
        root.cells.append(j)
    if t._nodes[0].value and m <= k:
        result.matches.append(ApproximateKey(List[UInt8](), m))
    var stack = List[_Frame]()
    stack.append(_Frame(t._nodes[0].child, 0, root^))
    var scratch = _Row(width)
    while len(stack):
        var top = len(stack) - 1
        var node = stack[top].child
        if node == -1:
            _ = stack.pop()
            continue
        ref edge = t._nodes[node]
        stack[top].child = edge.sibling
        var depth = stack[top].depth
        var row = _Row(width)
        # Keep the parent's row for siblings. Along an edge only two
        # mutable buffers are needed regardless of label length.
        for j in range(len(edge.label)):
            depth += 1
            if result.visited_bytes == Int.max:
                raise Error("edit visit count overflow")
            result.visited_bytes += 1
            if j == 0:
                _advance(
                    stack[top].row, depth, edge.label[j], query, k, cap, row
                )
            else:
                _advance(row, depth, edge.label[j], query, k, cap, scratch)
                swap(scratch, row)
            if row.minimum > k:
                break
        if row.minimum > k:
            result.pruned_subtrees += 1
            continue
        var score = row.get(m, cap)
        if edge.value and score <= k:
            _space(result.matches)
            result.matches.append(ApproximateKey(t._key(node), score))
        if edge.child != -1:
            _space(stack)
            stack.append(_Frame(edge.child, depth, row^))
    return result^
