"""Bounds from both beta tails after observing binary outcomes."""
from datastructures import ibeta_inv, ibetac_inv, beta_tails_many


def main() raises:
    print(ibeta_inv(7, 4, 0.025), ibetac_inv(7, 4, 0.025))
    var a: List[Float64] = [0.5, 1, 7, 128, 256]
    var b: List[Float64] = [0.5, 2, 4, 512, 256]
    var x: List[Float64] = [0.25, 0.5, 0.5, 0.25, 0.5]
    var batch = beta_tails_many[4](a, b, x)
    for result in batch:
        print(result.lower, result.upper)
