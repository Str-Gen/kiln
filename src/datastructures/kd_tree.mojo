"""Median-split planar kd-tree. See docs/blue1/kd_tree.md."""

from std.sys import size_of
from .convex_hull import IntPoint
from .rectangle_union import IntRect
from .closest_pair import _Site, _sites, _earlier


@fieldwise_init
struct KDRange(Copyable, Movable):
    """Owned original input IDs in tree order and number of boxes inspected."""

    var ids: List[Int]
    var visited: Int


@fieldwise_init
struct _Node(Copyable, Movable):
    var site: _Site
    var box: IntRect
    var left: Int
    var right: Int


def _by_y(a: _Site, b: _Site) -> Bool:
    if a.y != b.y:
        return a.y < b.y
    return a.x < b.x or (a.x == b.x and a.id < b.id)


def _check_box(box: IntRect) raises:
    IntPoint(box.left, box.bottom)._check()
    IntPoint(box.right, box.top)._check()
    if box.left > box.right or box.bottom > box.top:
        raise Error("reversed query box")


def _include(mut box: IntRect, b: IntRect):
    box.left = min(box.left, b.left)
    box.right = max(box.right, b.right)
    box.bottom = min(box.bottom, b.bottom)
    box.top = max(box.top, b.top)


@inline(.never)
def _build(
    mut nodes: List[_Node],
    order: List[_Site],
    other: List[_Site],
    vertical: Bool,
) -> Tuple[Int, Int]:
    var n = len(order)
    if n == 0:
        return -1, 0
    var mid = n // 2
    var p = order[mid]
    var box = IntRect(p.x, p.y, p.x, p.y)
    if n == 1:
        nodes.append(_Node(p, box^, -1, -1))
        return len(nodes) - 1, 1
    var a = List[_Site](capacity=mid)
    var b = List[_Site](capacity=n - mid - 1)
    var c = List[_Site](capacity=mid)
    var d = List[_Site](capacity=n - mid - 1)
    c.extend(order[:mid])
    d.extend(order[mid + 1 :])
    for q in other:
        if q.id == p.id:
            continue
        if _by_y(q, p) if vertical else _earlier(q, p):
            a.append(q)
        else:
            b.append(q)
    var left, h1 = _build(nodes, a, c, not vertical)
    var right, h2 = _build(nodes, b, d, not vertical)
    if left >= 0:
        _include(box, nodes[left].box)
    if right >= 0:
        _include(box, nodes[right].box)
    nodes.append(_Node(p, box^, left, right))
    return len(nodes) - 1, 1 + max(h1, h2)


struct KDTree(Copyable, Movable, Sized):
    """Immutable 2D median tree. Own point coordinates and original IDs.

    O(1+n log(n+1)) build, O(1+n) peak and retained space and copy cost.
    """

    var _nodes: List[_Node]
    var _root: Int
    var _height: Int

    def __init__(out self, points: List[IntPoint]) raises:
        """Borrow points. Retain duplicates. Reject coordinates beyond ±10⁹
        and oversized storage. Accept empty input.
        """
        if len(points) > Int.max // size_of[_Node]():
            raise Error("oversized kd-tree")
        var x = _sites(points)
        var y = x.copy()
        sort[stable=True](y, _by_y)
        var nodes = List[_Node](capacity=len(x))
        var root, height = _build(nodes, x, y, False)
        self._nodes = nodes^
        self._root = root
        self._height = height

    def __len__(self) -> Int:
        """Point count including duplicates in O(1)."""
        return len(self._nodes)

    def height(self) -> Int:
        """Number of levels, zero for empty, in O(1)."""
        return self._height

    def range_query(self, box: IntRect) raises -> KDRange:
        """Return all IDs in a closed box. Empty gives no matches.

        Reject reversed bounds and coordinates beyond ±10⁹. Borrow the
        box. O(1+visited) time, O(1+height) scratch plus output.
        """
        _check_box(box)
        var stack = List[Int](capacity=self._height)
        if self._root >= 0:
            stack.append(self._root)
        var ids = List[Int]()
        var visited = 0
        while len(stack):
            var i = stack.pop()
            ref node = self._nodes[i]
            visited += 1
            ref b = node.box
            if (
                b.left > box.right
                or b.right < box.left
                or b.bottom > box.top
                or b.top < box.bottom
            ):
                continue
            var p = node.site
            if (
                box.left <= p.x
                and p.x <= box.right
                and box.bottom <= p.y
                and p.y <= box.top
            ):
                ids.append(p.id)
            if node.right >= 0:
                stack.append(node.right)
            if node.left >= 0:
                stack.append(node.left)
        return KDRange(ids^, visited)
