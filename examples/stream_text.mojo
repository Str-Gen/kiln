"""Stream split UTF data and preserve original positions."""

from datastructures import (
    LineReader,
    LineRecord,
    UTF8Index,
    utf8_to_utf16,
    utf16_to_utf8,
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
    var units = List[UInt16](length=3, fill=0)
    var part = utf8_to_utf16(data, Span(units))
    print(part.status, part.next, part.written)
    var rest = utf8_to_utf16(data, Span(units), part.next)
    var bytes = List[UInt8](length=4, fill=0)
    var result = utf16_to_utf8(units[: rest.written], Span(bytes))
    print(String(from_utf8=bytes[: result.written]))
    var index = UTF8Index(data, 2)
    print(index.byte_offset(2), index.scalar(2))  # Emoji starts at byte 3.

    var reader = LineReader()

    def show(line: LineRecord):
        print(line.start, line.data, line.ending)

    reader.feed(StringSpan("first\r").as_bytes(), show)
    reader.feed(StringSpan("\nlast\r").as_bytes(), show)
    reader.finish(show)
