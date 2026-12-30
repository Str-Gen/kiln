"""Extract a heterogeneous range without copying an owned value."""

from std.memory import OwnedPointer
from datastructures import TupleSlice


def main():
    var row = (String("omit"), OwnedPointer(7), String("kept"), False)
    var pair = TupleSlice[1, 3].apply(row^)
    print(pair[0][], pair[1])
