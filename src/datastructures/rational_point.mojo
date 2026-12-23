"""Normalized common-denominator points. See docs/blue1/polygon_centroid.md."""

comptime _W = SIMD[DType.int128, 1]


def _factor(positive: _W, value: _W) -> _W:
    # Reduce before taking a magnitude, even for the most negative value.
    var a = positive
    var b = abs(value % positive)
    while b != 0:
        var r = a % b
        a = b
        b = r
    return a


struct RationalPoint(Equatable, ImplicitlyCopyable):
    """Own canonical coordinates (x/d,y/d). Keep the denominator positive.

    Fields are signed 128-bit scalars. Keep the reduced triple unchanged.
    Storage, equality and copy are constant size.
    """

    var x: _W
    var y: _W
    var denominator: _W

    def __init__(out self, x: _W, y: _W, denominator: _W = 1) raises:
        """Divide out the common GCD. Reject nonpositive denominators.

        O(log(d+1)) fixed-width steps for denominator d. O(1) scratch.
        """
        if denominator <= 0:
            raise Error("expected a positive point denominator")
        var divisor = _factor(_factor(denominator, x), y)
        self.x = x // divisor
        self.y = y // divisor
        self.denominator = denominator // divisor

    def __eq__(self, other: Self) -> Bool:
        """Compare two canonical values in O(1)."""
        return (
            self.x == other.x
            and self.y == other.y
            and self.denominator == other.denominator
        )
