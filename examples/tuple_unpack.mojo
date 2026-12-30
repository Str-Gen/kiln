"""Call a reader again without copying its input."""
from std.memory import OwnedPointer
from datastructures import unpack


def line(label: String, counter: OwnedPointer[Int]) -> String:
    return label + " " + String(counter[])


def main() raises:
    var fields = (String("requests"), OwnedPointer(4))
    print(unpack(line, fields))
    fields[1][] += 1
    print(unpack(line, fields))
