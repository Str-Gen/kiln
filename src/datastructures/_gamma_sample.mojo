"""Shared gamma proposal for shapes at least one."""
from std.math import log, sqrt
from .random_engines import RandomWordEngine
from .continuous_sampling import _normal_pairs, _unit_uniform
from .continuous_distribution import DistributionError


struct _GammaCore(ImplicitlyCopyable):
    var d: Float64
    var c: Float64

    def __init__(out self, shape: Float64):
        self.d = shape - 1.0 / 3
        self.c = 1 / (3 * sqrt(self.d))

    def draw[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        # Marsaglia–Tsang cube of a shifted normal. The polynomial
        # squeeze accepts most proposals without evaluating a logarithm.
        for _ in range(256):
            var z = _normal_pairs[1](engine)[0]
            var root = 1 + self.c * z
            if root <= 0:
                continue
            var v = root * root * root
            var u = _unit_uniform(engine)
            var z2 = z * z
            if (
                u < 1 - 0.0331 * z2 * z2
                or u == 0
                or log(u) <= 0.5 * z2 + self.d * (1 - v + log(v))
            ):
                return self.d * v
        raise DistributionError.convergence_failure
