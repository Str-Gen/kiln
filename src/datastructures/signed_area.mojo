"""Checked algebraic area. See docs/blue1/signed_area.md."""

from .convex_hull import IntPoint

comptime _Area = SIMD[DType.int128, 1]


def _cross(a: IntPoint, b: IntPoint) -> Int:
    # Each product has magnitude at most 10^18 after IntPoint checks.
    return a.x * b.y - b.x * a.y


def _add_area(total: _Area, term: Int) raises -> _Area:
    var change = _Area(term)
    if (term > 0 and total > _Area.max - change) or (
        term < 0 and total < _Area.min - change
    ):
        raise Error("signed area exceeds 128 bits")
    return total + change


def doubled_signed_area(ring: List[IntPoint]) raises -> _Area:
    """Return exact doubled signed area, positive for counterclockwise.

    Borrow the ring and include its closing edge. Short rings yield zero.
    Non-simple walks use algebraic area. Reject coordinates beyond ±10⁹
    or accumulator overflow. O(n+1) time and O(1) scratch.
    """
    if not len(ring):
        return 0
    var a = ring[len(ring) - 1].copy()
    a._check()
    var total = _Area(0)
    for b in ring:
        b._check()
        total = _add_area(total, _cross(a, b))
        a = b.copy()
    return total
