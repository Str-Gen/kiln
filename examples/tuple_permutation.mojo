"""Adapt stored fields to a function with a different argument order."""
from std.memory import OwnedPointer
from datastructures import TuplePermutation, unpack


def line(group: String, key: Int, count: OwnedPointer[Int]) -> String:
    return group + "/" + String(key) + " " + String(count[])


def main() raises:
    var row = (Int(3), OwnedPointer(17), String("jobs"))
    var args = TuplePermutation[2, 0, 1].apply(row^)
    print(unpack(line, args))
