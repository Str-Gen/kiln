"""Compare two inventory revisions with their common starting point."""
from datastructures import PersistentSegmentTree, IntSum


def main() raises:
    var stock = PersistentSegmentTree[IntSum]([4, 7, 5, 9])
    var restocked = stock.updated(1, 12)
    var sold = stock.updated(3, 3)
    print("original total", stock.aggregate_all())
    print("restocked total", restocked.aggregate_all())
    print("sold total", sold.aggregate_all())
    print("last two after sale", sold.query(2, 4))
