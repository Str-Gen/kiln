"""Exclusive byte-key pagination. See docs/blue1/prefix_page.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .radix_map import RadixMap


def _seek[
    T: Copyable & Deinitable
](
    t: RadixMap[T],
    root: Int,
    excess: Int,
    prefix: ImmSpan[UInt8, _],
    after: List[UInt8],
) -> Int:
    # A cursor outside the prefix interval precedes or follows every key.
    for i in range(min(len(prefix), len(after))):
        if prefix[i] != after[i]:
            return root if prefix[i] > after[i] else -1
    if len(after) < len(prefix):
        return root
    # Compare any unconsumed tail of the prefix root's label, then
    # descend only through children that can contain our lower bound.
    var pos = len(prefix)
    var node = root
    var skip = len(t._nodes[root].label) - excess
    while True:
        ref edge = t._nodes[node].label
        for i in range(skip, len(edge)):
            if pos == len(after) or edge[i] > after[pos]:
                return node
            if edge[i] < after[pos]:
                return t._after_subtree(root, node)
            pos += 1
        if pos == len(after):
            return t._next(root, node)
        var _, child = t._position(node, after[pos])
        if child == -1:
            return t._after_subtree(root, node)
        node = child
        skip = 0


def prefix_page[
    T: Copyable & Deinitable
](
    t: RadixMap[T],
    prefix: List[UInt8],
    after: Optional[List[UInt8]],
    limit: Int,
) raises -> List[List[UInt8]]:
    """Borrow a List prefix as for Span. None starts before the empty key."""
    return prefix_page(t, Span(prefix), after, limit)


def prefix_page[
    T: Copyable & Deinitable
](
    t: RadixMap[T],
    prefix: ImmSpan[UInt8, _],
    after: Optional[List[UInt8]],
    limit: Int,
) raises -> List[List[UInt8]]:
    """Return up to limit sorted keys with prefix, strictly after the cursor.

    None means no lower bound. Read the current map on each call.
    Missing prefix or zero limit gives no keys. Negative limit or
    byte-count overflow raises. Return detached full keys. O(1+prefix
    length+cursor length+keys+output bytes), constant traversal space.
    """
    if limit < 0:
        raise Error("negative radix page limit")
    var page = List[List[UInt8]]()
    if not limit:
        return page^
    var root, excess = t._prefix(prefix)
    if root == -1:
        return page^
    var node = root
    if after:
        node = _seek(t, root, excess, prefix, after.value())
    comptime slots = Int.max // size_of[List[UInt8]]()
    while node != -1:
        if t._nodes[node].value:
            if len(page) == slots:
                raise Error("radix page storage overflow")
            if len(page) == page.capacity():
                page.reserve(min(slots, max(1, 2 * len(page))))
            page.append(t._key(node))
            if len(page) == limit:
                break
        node = t._next(root, node)
    return page^
