"""Compute byte offsets without an intermediate list of lengths."""

from std.collections import ImmSpan
from datastructures import IntSum, transform_exclusive_scan


def main() raises:
    var words: List[String] = ["cat", "a", "window"]
    var offsets = transform_exclusive_scan[IntSum](
        ImmSpan(words), lambda word: word.byte_length()
    )
    print(offsets)
