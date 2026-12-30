"""Lend two independent tuples to a single field lookup."""

from std.memory import OwnedPointer
from datastructures import tuple_join


def main():
    var event = (String("read"), 42)
    var payload = Tuple[OwnedPointer[Int]](OwnedPointer(9))
    var fields = tuple_join(event, payload)
    print(fields[0], fields[1], fields[2][])
    payload[0][] += 1
    print(payload[0][])
