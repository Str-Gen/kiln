"""Feed two batches into the same running total without an output buffer."""

from datastructures import consume, consume_if


def main() raises:
    var entries: List[Int] = [12, -1, 5, 9, -4]
    var total = 0

    def add(amount: Int) raises {mut total}:
        total += amount

    var first = consume(entries[:2], add)
    var last = consume_if(entries[2:], lambda amount: amount > 0, add)
    print(first + last.matched, "entries, total", total)
