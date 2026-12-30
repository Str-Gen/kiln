"""Reject an endpoint outside the input tuple's type list."""

from datastructures import TupleSlice


def main():
    print(len(TupleSlice[1, 3].apply((1, 2))))
