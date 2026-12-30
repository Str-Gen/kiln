"""Suppress the first detail before reconstructing pairs."""

from datastructures import haar_analysis, haar_synthesis


def main() raises:
    var x: List[Float64] = [3, 5, 8, 9, 10]
    var bands = haar_analysis(x)
    bands[3] = 0
    print(haar_synthesis(bands))
