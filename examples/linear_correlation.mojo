"""Locate a short template inside a finite signal."""

from datastructures import linear_correlation


def main() raises:
    var pattern: List[Float64] = [1, -2, 1]
    var signal: List[Float64] = [0, 0, 1, -2, 1, 0, 0]
    var scores = linear_correlation(pattern, signal)
    var best = 0
    for i in range(1, len(scores)):
        if scores[i] > scores[best]:
            best = i
    print("Match at lag", best - (len(pattern) - 1))
