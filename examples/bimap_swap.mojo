"""Exchange two reservations without copying the occupants."""
from datastructures import BiMap


def main() raises:
    var desks = BiMap[Int, String]()
    _ = desks.insert(15, "Ada")
    _ = desks.insert(27, "Bea")
    if desks.swap_partners(27, 15):
        print(desks.right_for(15), desks.left_for("Ada"))
