"""Reject an invalid ordering of tuple indices."""

from datastructures import TupleSlice


def main():
    print(len(TupleSlice[2, 1].apply((1, 2))))
