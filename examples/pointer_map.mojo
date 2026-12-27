from std.memory import OwnedPointer
from datastructures import PointerMap


def main() raises:
    var names = PointerMap[Int, String]()
    _ = names.insert(5, OwnedPointer(String("old")))
    _ = names.insert(2, OwnedPointer(String("first")))
    var old = names.replace(5, OwnedPointer(String("new")))
    print(old[], names[5])
    for i in range(len(names)):
        print(names.key_at(i))
