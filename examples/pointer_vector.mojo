from std.memory import OwnedPointer
from datastructures import PointerVector


def main() raises:
    var rows = PointerVector[String]()
    rows.adopt(OwnedPointer(String("start")))
    rows.insert(0, OwnedPointer(String("before")))
    var old = rows.replace(1, OwnedPointer(String("after")))
    print(rows[0], old[], rows[1])
    var first = rows.extract(0)
    print(first[])
