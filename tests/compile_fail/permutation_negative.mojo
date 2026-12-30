"""Reject an invalid tuple permutation (negative)."""
from datastructures import TuplePermutation


def main():
    _ = TuplePermutation[0, -1].apply((Int(1), Int(2)))
