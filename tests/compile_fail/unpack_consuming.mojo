"""A borrowed tuple cannot supply an owning callback parameter."""
from std.memory import OwnedPointer
from datastructures import unpack


def take(var owner: OwnedPointer[Int]) -> Int:
    return owner[]


def main() raises:
    var fields = (OwnedPointer(7),)
    print(unpack(take, fields))
