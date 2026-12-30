"""Inspect a low band followed by signed pair details."""

from datastructures import haar_analysis


def main() raises:
    var levels: List[Float64] = [4, 4, 8, 2, 9]
    print(haar_analysis(levels))
