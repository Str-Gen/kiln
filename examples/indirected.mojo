"""Read a queue of shared records in queue order, including repeated owners."""

from std.memory import ArcPointer

from datastructures import indirected


def main() raises:
    var start = ArcPointer(String("start"))
    var end = ArcPointer(String("finish"))
    var owners: List[ArcPointer[String]] = [start, end, start]
    var names = indirected(owners)
    print(names[1])
    for name in names:
        print(name)
