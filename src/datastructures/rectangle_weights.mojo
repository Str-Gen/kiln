"""Weighted point sums by event sweep. See docs/blue1/rectangle_weights.md."""

from std.sys import size_of
from .rectangle_union import IntRect
from .fenwick_2d import _GridSum, _grid_value
from ._compressed_fenwick import _CompressedFenwick


@fieldwise_init
struct WeightedPoint(ImplicitlyCopyable):
    """A signed integer position and signed Int64 contribution."""

    var x: Int
    var y: Int
    var weight: Int64


@fieldwise_init
struct _Boundary(ImplicitlyCopyable):
    var at: Int
    var code: Int


def rectangle_weights(
    points: List[WeightedPoint], regions: List[IntRect]
) raises -> List[Int64]:
    """Sum weights for [left,right) x [bottom,top) in input order.

    Borrow both Lists and return an owned answer. Empty rectangles
    give zero. Reject reversed bounds, storage limits and final sums
    outside Int64. For n points and q regions, O(1+(n+q) log(n+q+1))
    worst-case time and O(1+n+q) space.
    """
    var n = len(points)
    var q = len(regions)
    if n > Int.max // size_of[_GridSum]() or q > Int.max // (
        2 * size_of[_Boundary]()
    ):
        raise Error("point sweep exceeds storage")
    for box in regions:
        if box.left > box.right or box.bottom > box.top:
            raise Error("inverted point query")
    if n == 0 or q == 0:
        return List[Int64](length=q, fill=0)

    var edges = List[_Boundary](capacity=2 * q)
    for i in range(q):
        ref box = regions[i]
        if box.left != box.right and box.bottom != box.top:
            edges.append(_Boundary(box.left, 2 * i))
            edges.append(_Boundary(box.right, 2 * i + 1))
    if not edges:
        return List[Int64](length=q, fill=0)
    sort[stable=True](edges, lambda a, b: a.at < b.at)
    var order = List[Int](length=n, fill_with=lambda i: i)
    sort[stable=True](order, lambda i, j: points[i].x < points[j].x)
    var ys = List[Int](length=n, fill_with=lambda i: points[i].y)
    var tree = _CompressedFenwick(ys^)
    var totals = List[_GridSum](length=q, fill=0)
    var cursor = 0
    for edge in edges:
        # Process all boundaries at x before adding any point at x.
        while cursor < n and points[order[cursor]].x < edge.at:
            ref p = points[order[cursor]]
            tree.add(p.y, _GridSum(p.weight))
            cursor += 1
        var i = edge.code // 2
        ref box = regions[i]
        var strip = tree.before(box.top) - tree.before(box.bottom)
        totals[i] += strip if edge.code % 2 else -strip

    var result = List[Int64](capacity=q)
    for total in totals:
        result.append(_grid_value(total))
    return result^
