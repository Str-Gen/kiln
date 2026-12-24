"""Keep state changes, including a return to a previous state."""

from std.collections import ImmSpan
from datastructures import unique_lanes


def main():
    var states: List[UInt8] = [1, 1, 1, 4, 4, 3, 4, 4, 4, 1]
    var changes = unique_lanes[8](ImmSpan(states))
    print(changes.collect())
