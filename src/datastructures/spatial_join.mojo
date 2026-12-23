"""Streaming dual-tree R-tree joins. See docs/blue1/spatial_join.md."""

from .r_tree import RTree, Box, _Node


@fieldwise_init
struct _JoinFrame(ImplicitlyCopyable):
    var left: Int
    var right: Int
    var i: Int
    var j: Int


def _touches[
    T: Copyable & Deinitable, D: Int
](box: Box[D], node: _Node[T, D]) -> Bool:
    for entry in node.entries:
        if box.intersects(entry.box):
            return True
    return False


def _join[
    same: Bool,
    T: Copyable & Deinitable,
    U: Copyable & Deinitable,
    D: Int,
    M: Int,
    N: Int,
](
    left: RTree[T, D, M],
    right: RTree[U, D, N],
    visit: Some[def(Int, Int) -> Bool],
) -> Bool:
    if not len(left) or not len(right):
        return True
    var depth = (
        max(left._nodes[left._root].level, right._nodes[right._root].level) + 1
    )
    var stack = List[_JoinFrame](capacity=depth)
    stack.append(_JoinFrame(left._root, right._root, 0, 0))
    while stack:
        var f = stack.pop()
        ref a = left._nodes[f.left]
        ref b = right._nodes[f.right]
        # Align levels. A higher child only descends once, even when
        # several entries of the shorter root intersect its cover.
        if a.level > b.level:
            for i in range(f.i, len(a.entries)):
                ref x = a.entries[i]
                if _touches(x.box, b):
                    f.i = i + 1
                    stack.append(f)
                    stack.append(_JoinFrame(x.child, f.right, 0, 0))
                    break
            continue
        if b.level > a.level:
            for j in range(f.j, len(b.entries)):
                ref y = b.entries[j]
                if _touches(y.box, a):
                    f.j = j + 1
                    stack.append(f)
                    stack.append(_JoinFrame(f.left, y.child, 0, 0))
                    break
            continue

        while f.i < len(a.entries):
            # In a diagonal node pair inspect one triangle. Recurse on
            # its diagonal only for branches, never for a leaf record.
            comptime if same:
                if f.left == f.right:
                    f.j = max(f.j, f.i + Int(a.level == 0))
            if f.j == len(b.entries):
                f.i += 1
                f.j = 0
                continue
            ref x = a.entries[f.i]
            ref y = b.entries[f.j]
            f.j += 1
            if not x.box.intersects(y.box):
                continue
            if a.level:
                stack.append(f)
                stack.append(_JoinFrame(x.child, y.child, 0, 0))
                break
            var i = x.record.value().id
            var j = y.record.value().id
            comptime if same:
                if not visit(min(i, j), max(i, j)):
                    return False
            else:
                if not visit(i, j):
                    return False
    return True


def intersection_join[
    T: Copyable & Deinitable, U: Copyable & Deinitable, D: Int, M: Int, N: Int
](
    left: RTree[T, D, M],
    right: RTree[U, D, N],
    visit: Some[def(Int, Int) -> Bool],
) -> Bool:
    """Visit intersecting (left ID, right ID) pairs, including diagonals.

    Borrow both trees. Empty completes. False cancels immediately and
    returns False. No payload copies. O(1+nmD) worst case plus callbacks
    for n and m records, O(1+max height) scratch.
    """
    return _join[False](left, right, visit)


def self_intersection_join[
    T: Copyable & Deinitable, D: Int, M: Int
](tree: RTree[T, D, M], visit: Some[def(Int, Int) -> Bool]) -> Bool:
    """Visit distinct intersecting pairs once each, lesser ID first.

    Borrow the tree. Empty completes. False cancels immediately and
    returns False. No payload copies. O(1+n²D) worst case plus callbacks,
    O(1+height) scratch.
    """
    return _join[True](tree, tree, visit)
