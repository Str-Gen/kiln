"""Fill a reusable aligned row without initializing unused slots."""
from datastructures import AlignedScratch


def main() raises:
    var row = AlignedScratch[Int, 64](16)
    row.append(11)
    row.extend(5, init_with=lambda i: i * i)
    row.span()[0] = 0
    print(row.span())
    row.clear()
    row.extend(3, init_with=lambda i: 10 + i)
    print(row.span(), row.remaining())
