"""Reject an invalid tuple permutation (range)."""
from datastructures import TuplePermutation


def main():
    _ = TuplePermutation[0, 2].apply((Int(1), Int(2)))
