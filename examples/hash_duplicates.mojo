"""Add counts in arrival order, then explicitly replace a total."""
from datastructures import HashMap, HashEntry


def main() raises:
    var counts = HashMap[String, Int]()
    var rows: List[HashEntry[String, Int]] = [
        HashEntry(String("red"), 3),
        HashEntry(String("blue"), 2),
        HashEntry(String("red"), 4),
    ]

    def add(key: String, mut total: Int, row: HashEntry[String, Int]):
        total += row.value

    _ = counts.insert_range(rows, on_duplicate=add)
    print(counts.borrow_value("red"))
    _ = counts.insert_or_assign_range(rows)
    print(counts.borrow_value("red"))
