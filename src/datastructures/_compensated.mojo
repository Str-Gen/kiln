"""Compensated sums of bounded Float64 terms shared by numeric modules."""


struct _Compensated:
    var _sum: Float64
    var _error: Float64

    def __init__(out self):
        self._sum = 0
        self._error = 0

    def add(mut self, x: Float64):
        # Recover the rounding error using the larger term first.
        var total = self._sum + x
        if abs(self._sum) >= abs(x):
            self._error += (self._sum - total) + x
        else:
            self._error += (x - total) + self._sum
        self._sum = total

    def value(self) -> Float64:
        return self._sum + self._error
