"""Keep the first label assigned to each identifier."""
from datastructures import HashMap, HashEntry


def main() raises:
    var labels = HashMap[Int, String]()
    var rows: List[HashEntry[Int, String]] = [
        HashEntry(3, String("red")),
        HashEntry(7, String("green")),
        HashEntry(3, String("blue")),
    ]
    print(labels.insert_range(rows), "new keys")
    print(labels.borrow_value(3), labels.borrow_value(7))
