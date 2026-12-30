"""Recover a periodic delay from the largest cross-correlation."""

from datastructures import circular_correlation


def main() raises:
    var reference: List[Float64] = [1, 3, 2, 0, 0]
    var delayed: List[Float64] = [0, 0, 1, 3, 2]
    var scores = circular_correlation(reference, delayed)
    var peak = 0
    for lag in range(1, len(scores)):
        if scores[lag] > scores[peak]:
            peak = lag
    print("Delay in samples", peak)
