from std.collections import MutSpan
from datastructures import map_values


def main() raises:
    var rows: List[Tuple[String, Int]] = [("east", 42), ("west", 25)]
    var counts = map_values(MutSpan(rows))
    for ref v in counts:
        v += 1
    print(rows[0][0], counts[0])
