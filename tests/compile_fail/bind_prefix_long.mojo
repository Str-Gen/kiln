"""Reject a prefix outside the function signature."""
from datastructures import bind_front


def read(a: Int) -> Int:
    return a


def main():
    _ = bind_front(read, (Int(1), Int(2)))
