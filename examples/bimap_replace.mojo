"""Rename both sides of a relation without transient conflicts."""
from datastructures import BiMap


def main() raises:
    var slots = BiMap[String, Int]()
    _ = slots.insert("sales", 17)
    _ = slots.insert("support", 12)
    print(slots.replace_pair("sales", "billing", 12))
    print(slots.replace_pair("sales", "billing", 22))
    print(slots.left_for(22), slots.right_for("support"))
