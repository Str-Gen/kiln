"""Query an ordered immutable trace without repeating overlaps."""
from datastructures import DisjointSparseTable, Monoid


struct Trace(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def main() raises:
    var values: List[String] = ["open ", "read ", "check ", "close"]
    var table = DisjointSparseTable[Trace](values)
    print(table.query(1, 4))
