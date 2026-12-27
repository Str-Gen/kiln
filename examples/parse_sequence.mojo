"""Consume a complete version marker or leave the cursor in place."""
from datastructures import ByteLiteral, ByteBetween, byte_then, parse_next


def main() raises:
    var version = byte_then(ByteLiteral("v"), ByteBetween(48, 57))
    var cursor = 0
    var text = "v2v?"
    while parse_next(cursor, version, text):
        print(cursor)
