"""A borrowed schedule of every room and time slot."""
from std.collections import ImmSpan
from datastructures import cartesian_pairs


def main() raises:
    var rooms = [String("A"), String("B")]
    var hours = [9, 12, 15]
    for slot in cartesian_pairs(ImmSpan(rooms), ImmSpan(hours)):
        print(slot.first(), slot.second())
