"""Evaluate complementary error quantiles without forming 1-q."""
from datastructures import erf_inv, erfc_inv, erfc_inv_many
from std.math import erfc


def main() raises:
    print(erf_inv(0.5), erfc_inv(0.5))
    var q: List[Float64] = [1, 0.5, 0.05, 1e-25, 1e-200]
    var batch = erfc_inv_many[4](q)
    for x in batch:
        print(x, erfc(x))
