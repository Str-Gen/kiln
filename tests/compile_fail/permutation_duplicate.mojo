"""Reject an invalid tuple permutation (duplicate)."""
from datastructures import TuplePermutation


def main():
    _ = TuplePermutation[1, 1].apply((Int(1), Int(2)))
