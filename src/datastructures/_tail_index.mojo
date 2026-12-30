"""Exact binary64 prefix fast path for weighted tail means."""

from std.math import abs, isfinite, nan


def _sum_exact(a: Float64, b: Float64) -> Float64:
    # FastTwoSum, larger magnitude first. Only the exact case is useful.
    var s = a + b
    if not isfinite(s):
        return nan[.float64]()
    if abs(a) < abs(b):
        return s if s - b == a else nan[.float64]()
    return s if s - a == b else nan[.float64]()


def _extend(a: Float64, x: Float64, w: Float64) -> Float64:
    # Nonzero products have at most 106 significant bits. This
    # conservative cutoff keeps a nonzero FMA residual representable.
    if not x:
        return a
    var y = x * w
    if not isfinite(y) or abs(y) < 1e-280 or x.fma(w, -y):
        return nan[.float64]()
    return _sum_exact(a, y)


struct _Totals[d: Int](Copyable, Movable):
    var mass: Float64
    var score: Float64
    var columns: Array[Float64, Self.d]

    def __init__(out self):
        self.mass = 0
        self.score = 0
        self.columns = Array[Float64, Self.d](fill=0)

    def advance(
        mut self, x: Float64, w: Float64, values: Array[Float64, Self.d]
    ) -> Bool:
        # The caller guarantees exact partial weights. A failed
        # accumulator is discarded, never appended to the index.
        self.mass += w
        self.score = _extend(self.score, x, w)
        if not isfinite(self.score):
            return False
        for i in range(Self.d):
            self.columns[i] = _extend(self.columns[i], values[i], w)
            if not isfinite(self.columns[i]):
                return False
        return True
