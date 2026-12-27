from std.memory import OwnedPointer
from datastructures import PointerVector


def main() raises:
    var source = PointerVector[Int]()
    var target = PointerVector[Int]()
    for i in range(5):
        source.adopt(OwnedPointer(i))
    target.adopt(OwnedPointer(10))
    target.transfer(0, source, 1, 4)
    for i in range(len(target)):
        print(target[i])
