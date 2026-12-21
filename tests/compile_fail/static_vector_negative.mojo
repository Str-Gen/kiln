"""A negative inline capacity is a compile-time error."""

from datastructures import StaticVector


def main():
    _ = StaticVector[Int, -1]()
