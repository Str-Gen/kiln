"""Compensated Euclidean prefixes. See docs/blue1/polyline_index.md."""

from std.math import isfinite, sqrt
from .ball_tree import Point
from .convex_hull import IntPoint
from .segment_projection import _squared_length
from .variable_histogram import _edge_index
from .weighted_histogram import _Sum


def _advance(total: _Sum, length2: Int) raises -> _Sum:
    if length2 == 0:
        return total
    var next_sum = total.plus(sqrt(Float64(length2)))
    if next_sum.main + next_sum.correction <= total.main + total.correction:
        raise Error("positive segment lost at Float64 prefix precision")
    return next_sum


def _interpolate(a: IntPoint, b: IntPoint, t: Float64) -> Point[2]:
    return Point[2](
        [
            Float64(a.x) + t * Float64(b.x - a.x),
            Float64(a.y) + t * Float64(b.y - a.y),
        ]
    )


struct PolylineIndex(Copyable, Movable, Sized):
    """Own a vertex snapshot and rounded Float64 arc lengths.

    Storage and independent copies O(n). See docs/blue1/polyline_index.md.
    """

    var _points: List[IntPoint]
    var _prefix: List[Float64]

    def __init__(out self, points: List[IntPoint]) raises:
        """Borrow and index a nonempty path in O(n) time. Allow repeats.

        Reject coordinates beyond ±10⁹ or distinct consecutive vertices
        whose compensated length prefixes would not strictly increase.
        """
        if not len(points):
            raise Error("empty polyline")
        for p in points:
            p._check()
        var prefix = List[Float64](capacity=len(points))
        var total = _Sum(0, 0)
        prefix.append(0)
        for i in range(1, len(points)):
            total = _advance(total, _squared_length(points[i - 1], points[i]))
            prefix.append(total.main + total.correction)
        self._points = List[IntPoint](
            length=len(points), fill_with=lambda i: points[i].copy()
        )
        self._prefix = prefix^

    def __len__(self) -> Int:
        """Return the number of input vertices in O(1)."""
        return len(self._points)

    def total_length(self) -> Float64:
        """Read total length in O(1). Zero if all vertices coincide."""
        return self._prefix[len(self) - 1]

    def prefix_length(self, i: Int) raises -> Float64:
        """Read the prefix at vertex i in O(1). Reject invalid indices."""
        if i < 0 or i >= len(self):
            raise Error("polyline vertex out of bounds")
        return self._prefix[i]

    def point_at(self, distance: Float64) raises -> Point[2]:
        """Own an interpolated point in O(log(n+1)) time and O(1) space.

        Require a finite distance in [0,total_length()]. Stored prefixes
        select the original vertex exactly. Accept zero on a point path.
        """
        if (
            not isfinite(distance)
            or distance < 0
            or distance > self.total_length()
        ):
            raise Error("distance outside polyline")
        var i = _edge_index(self._prefix, distance)
        ref a = self._points[i]
        if distance == self._prefix[i]:
            return Point[2]([Float64(a.x), Float64(a.y)])
        ref b = self._points[i + 1]
        var left = distance - self._prefix[i]
        var right = self._prefix[i + 1] - distance
        var width = self._prefix[i + 1] - self._prefix[i]
        if left <= right:
            return _interpolate(a, b, left / width)
        return _interpolate(b, a, right / width)
