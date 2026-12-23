"""Engine-injected continuous sampling."""

from std.math import isfinite, sqrt
from .random_engines import RandomWordEngine, random_bits


def _unit_uniform[E: RandomWordEngine](mut engine: E) -> Float64:
    return (
        Float64(random_bits[53](engine))
        * 0.00000000000000011102230246251565404236316680908203125
    )


struct TriangleSampler(ImplicitlyCopyable):
    """Triangular law with caller-owned random engine and finite support."""

    var _a: Float64
    var _mode: Float64
    var _c: Float64
    var _width: Float64
    var _split: Float64

    def __init__(out self, a: Float64, mode: Float64, c: Float64) raises:
        """Require finite ordered parameters and finite positive width."""
        var width = c - a
        if not (
            isfinite(a)
            and isfinite(mode)
            and isfinite(c)
            and isfinite(width)
            and a <= mode <= c
            and width > 0
        ):
            raise Error("invalid triangle parameters")
        self._a = a
        self._mode = mode
        self._c = c
        self._width = width
        self._split = (mode - a) / width

    def from_unit(self, u: Float64) raises -> Float64:
        """Map finite u in [0,1] to the inverse CDF in O(1)."""
        if not isfinite(u) or u < 0 or u > 1:
            raise Error("triangle unit input outside [0,1]")
        if u == 0:
            return self._a
        if u == 1:
            return self._c
        if u == self._split:
            return self._mode
        if u < self._split:
            return min(
                self._mode,
                self._a + (self._mode - self._a) * sqrt(u / self._split),
            )
        var right_width = self._c - self._mode
        var ratio = min(1.0, (1 - u) / (right_width / self._width))
        var root = sqrt(ratio)
        if ratio < 0.25:
            return max(self._mode, self._c - right_width * root)
        # Rationalize 1-sqrt(ratio) near the mode, using the probability
        # difference directly so tiny positive variates remain distinguishable.
        var offset = self._width * (u - self._split) / (1 + root)
        return min(self._c, self._mode + offset)

    def sample[E: RandomWordEngine](self, mut engine: E) raises -> Float64:
        """Draw from injected independent uniform engine; only it mutates."""
        return self.from_unit(_unit_uniform(engine))
