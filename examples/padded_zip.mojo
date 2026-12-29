"""Match rows up to the longer input, keeping unmatched values."""
from datastructures import padded_zip


def main() raises:
    var names: List[String] = ["A", "B", "C"]
    var counts: List[Int] = [3, 5]
    var rows = padded_zip(
        Span(names), Span(counts), left_fill=String("?"), right_fill=0
    )
    for name, count in rows:
        print(name, count)
