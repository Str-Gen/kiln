"""Drop zero stock and release unused capacity."""
from datastructures import HashMap


def positive(item: String, stock: Int) -> Bool:
    return stock > 0


def main() raises:
    var counts = HashMap[String, Int]()
    counts.reserve(100)
    _ = counts.insert("spools", 3)
    _ = counts.insert("brushes", 0)
    print("removed", counts.retain(positive))
    print("spools", counts.borrow_value("spools"))
    print("slots", counts.capacity())
