from std.memory import OwnedPointer
from datastructures import PointerVector


def duplicate(value: String) raises -> OwnedPointer[String]:
    return OwnedPointer(value.copy())


def main() raises:
    var text = PointerVector[String]()
    text.adopt(OwnedPointer(String("value")))
    var other = text.clone_with(duplicate)
    other[0].write(" changed")
    print(text[0], other[0])
