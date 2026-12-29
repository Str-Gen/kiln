"""Reading a pointee through a view cannot extend a local owner's lifetime."""

from std.memory import OwnedPointer

from datastructures import indirected


def escape[o: ImmOrigin](ref[o] other: Int) raises -> ref[o] Int:
    var local = List[OwnedPointer[Int]]()
    local.append(OwnedPointer(42))
    return indirected(local)[0]


def main() raises:
    var other = 0
    print(escape(other))
