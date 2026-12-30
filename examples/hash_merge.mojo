"""Move new keys and leave conflicts for separate handling."""
from datastructures import HashMap


def main() raises:
    var live = HashMap[Int, String, probe_width=16]()
    var incoming = HashMap[Int, String]()
    _ = live.insert(1, "ready")
    _ = incoming.insert(1, "retry")
    _ = incoming.insert(2, "pending")
    print(live.merge(incoming), "moved")
    print(live.borrow_value(1), live.borrow_value(2))
    print("conflict", incoming.borrow_value(1))
