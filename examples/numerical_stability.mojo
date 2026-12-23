"""Checked scalar arithmetic using the public package."""

from datastructures import (
    central_difference,
    scaled_norm,
    softmax,
    log_sum_exp,
    CompensatedSum,
)


def main() raises:
    var a = CompensatedSum()
    var b = CompensatedSum()
    a.add(-1e20)
    b.add(1e20)
    b.add(1)
    a.merge(b)
    print(a.value())

    var scores: List[Float64] = [1000, 1001, 999]
    print(log_sum_exp(scores), softmax(scores))

    var sides: List[Float64] = [3e200, 4e200]
    print(scaled_norm(sides), scaled_norm[1](sides))

    var d = central_difference(lambda t: t * t, 3)
    print(d.value, d.error, d.evaluations)
