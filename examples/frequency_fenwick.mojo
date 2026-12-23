"""Look up occurrence ranks without expanding the counts."""
from datastructures import FrequencyFenwick


def main() raises:
    var counts: List[Int64] = [0, 2, 0, 3]
    var table = FrequencyFenwick(counts)
    print(table.select(1), table.select(2), table.select(5))
    table.add(1, -1)
    print(table.total(), table.select(1))
