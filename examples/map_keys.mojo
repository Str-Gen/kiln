from std.collections import ImmSpan
from datastructures import map_keys


def main():
    var rows: List[Tuple[String, Int]] = [("east", 42), ("west", 25)]
    for name in map_keys(ImmSpan(rows)):
        print(name)
