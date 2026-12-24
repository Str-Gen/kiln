"""Gaussian coordinate change for Poisson and gamma tails."""

from std.collections import Array


comptime _POISSON_ORDER = 48


def _jacobian() -> Array[Float64, _POISSON_ORDER + 1]:
    # Invert u**2/2 = r - log(1+r) on the branch with sign(u)=sign(r).
    # If r=u*A(u), then A**2 + u*A*A' = 1+u*A. Match coefficients,
    # then differentiate r to get the change-of-variable factor.
    var a = Array[Float64, _POISSON_ORDER + 1](fill=0)
    a[0] = 1
    for n in range(1, _POISSON_ORDER + 1):
        var product = Float64(0)
        for i in range(1, n):
            product += a[i] * a[n - i]
        a[n] = a[n - 1] / Float64(n + 2) - product * 0.5
    for i in range(1, _POISSON_ORDER + 1):
        a[i] *= Float64(i + 1)
    return a^
