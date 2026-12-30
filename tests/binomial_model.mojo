"""Small exact-count probability sums independent of the beta integral."""

from std.math import abs
from std.testing import assert_true


def probability(n: Int, k: Int, p: Float64, *, greater: Bool) -> Float64:
    var total = Float64(0)
    var choose = 1
    for j in range(n + 1):
        if j >= k if greater else j <= k:
            var term = Float64(choose)
            for _ in range(j):
                term *= p
            for _ in range(n - j):
                term *= 1 - p
            total += term
        choose = choose * (n - j) // (j + 1)
    return total


def near(x: Float64, y: Float64, tol: Float64 = 2e-12) raises:
    assert_true(abs(x - y) <= tol * abs(y) + 1e-323)
