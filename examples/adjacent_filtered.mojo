"""Find recoveries from a drop using the preceding observation."""

from std.collections import ImmSpan
from datastructures import adjacent_filtered


def main():
    var prices: List[Int] = [90, 50, 60, 55, 60]
    var rises = adjacent_filtered[False](ImmSpan(prices), lambda a, b: a < b)
    print(rises.collect())
