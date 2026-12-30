"""Estimate a generalized Pareto tail from a small illustrative sample."""
from datastructures import ThresholdTail


def main() raises:
    var levels: List[Float64] = [5, 7, 5, 12, 10, 11, 14, 18, 16, 19, 32]
    var tail = ThresholdTail(10)
    tail.update_all[8](levels)
    var model = tail.fit()
    print("rate", model.rate(), "shape", model.shape(), "scale", model.scale())
