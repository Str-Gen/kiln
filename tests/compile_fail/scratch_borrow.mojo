"""Clearing scratch invalidates every initialized element borrow."""
from datastructures import AlignedScratch


def main() raises:
    var row = AlignedScratch[String](1)
    row.append("data")
    var view = row.span()
    row.clear()
    print(view[0])
