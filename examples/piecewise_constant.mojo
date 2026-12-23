from std.collections import Span
from datastructures import PiecewiseConstantSampler, MT19937


def main() raises:
    var knots: Array[Float64, 3] = [0, 1, 3]
    var weights: Array[Float64, 2] = [2, 1]
    var law = PiecewiseConstantSampler(Span(knots), Span(weights))
    var rng = MT19937(1)
    for _ in range(4):
        print(law.sample(rng))
