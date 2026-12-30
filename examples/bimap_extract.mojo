"""Extracting from either side returns the original pair in left-right order."""
from datastructures import BiMap


def main() raises:
    var users = BiMap[String, Int]()
    _ = users.insert("Ada", 17)
    var entry = users.extract_right(17)
    print(entry.value()[0], entry.value()[1], len(users))
