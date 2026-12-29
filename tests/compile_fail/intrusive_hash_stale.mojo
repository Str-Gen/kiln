"""A bucket iterator must not survive a change to the chain."""

from datastructures import HashNode, IntrusiveHash


def main() raises:
    var rows = [HashNode(1, 2)]
    var table = IntrusiveHash(Span(rows), buckets=1)
    _ = table.insert(0)
    var slots = table.bucket_slots(0)
    table.unlink(0)
    for i in slots:
        print(i)
