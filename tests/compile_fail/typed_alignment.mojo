"""A byte minimum is a power of two, even below the natural alignment."""
from datastructures import typed_alignment


def main():
    print(typed_alignment[Int, 3]())
