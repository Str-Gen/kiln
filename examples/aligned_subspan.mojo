from std.collections import Span
from datastructures import aligned_subspan


def main() raises:
    var storage = List[UInt8](length=64, fill=0)
    var record = aligned_subspan(Span(storage)[3:], 24, 16)
    record[0] = 42
    print(len(record), record[0])
