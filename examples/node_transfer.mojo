"""Promote pending jobs without copying their payloads."""
from datastructures import MapTransfer, OrderedMap


def main() raises:
    var pending = OrderedMap[Int, String]()
    var active = OrderedMap[Int, String]()
    _ = pending.insert_or_assign(42, "index")
    _ = active.insert_or_assign(42, "fetch")
    if pending.transfer_to(42, active) == MapTransfer.conflict:
        print("still pending", pending[42])
    _ = active.remove(42)
    if pending.transfer_to(42, active) == MapTransfer.moved:
        print("active", active[42])
