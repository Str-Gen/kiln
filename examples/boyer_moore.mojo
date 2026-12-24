"""Compile once and keep overlapping byte offsets."""
from datastructures import BoyerMoorePattern


def main():
    var pattern = BoyerMoorePattern("ana")
    print(pattern.find_all[16]("banana"))
    print(pattern.find_first[16]("bananas", 2))
    print(pattern.find_all[16]("ananana"))
