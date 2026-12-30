"""Sort tagged records without comparing or copying their payloads."""
from datastructures import sample_sort


def priority(row: Tuple[Int32, String]) -> Int32:
    return row[0]


def main() raises:
    var rows: List[Tuple[Int32, String]] = [
        (Int32(2), String("send")),
        (Int32(1), String("read")),
        (Int32(2), String("close")),
    ]
    sample_sort(rows, priority, workers=2)
    for row in rows:
        print(row[0], row[1])
