"""Probe compact metadata before comparing full keys."""

from std.sys import simd_width_of
from datastructures import HashMap, HashSet


def main() raises:
    comptime width = simd_width_of[UInt8]()
    var counts = HashMap[String, Int, probe_width=width]()
    var seen = HashSet[String, probe_width=width]()
    counts.reserve(64)
    seen.reserve(64)
    for word in ["ash", "clay", "ash", "sand"]:
        if seen.insert(word):
            _ = counts.insert(word, 1)
        else:
            counts.borrow_value(word) += 1
    print(len(seen), counts.borrow_value("ash"))  # 3 2
