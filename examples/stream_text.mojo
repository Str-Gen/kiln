"""Stream split UTF data and preserve original positions."""

from datastructures import (
    UTF8Validator,
)


def main() raises:
    var text = String("aé😀")
    var data = StringSpan(text).as_bytes()
    var check = UTF8Validator()
    check.feed(data[:2])  # Interrupted two-byte scalar.
    print(check.consumed(), check.valid_up_to())
    check.feed(data[2:])
    check.finish()
    print(check.scalar_count())
