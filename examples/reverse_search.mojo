"""Split a path after the final slash, ignoring trailing separators."""
from datastructures import find_last, find_last_not, find_last_if


def main():
    var path: List[UInt8] = [47, 97, 47, 98, 99, 47, 47]
    var stop = find_last_not[4](path, UInt8(47)) + 1
    print(find_last[4](path[:stop], UInt8(47)), stop)
    var events: List[String] = ["run", "stop", "wait"]
    print(find_last_if(events, lambda s: s == "stop"))
