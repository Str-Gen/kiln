"""A dereferenced shared owner stays immutable through the range."""

from std.memory import ArcPointer

from datastructures import indirected


def main() raises:
    var local = List[ArcPointer[Int]]()
    local.append(ArcPointer(42))
    var view = indirected(local)
    view[0] = 7
    print(view[0])
