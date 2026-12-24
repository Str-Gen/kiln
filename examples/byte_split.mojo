"""Keep leading and trailing empty fields while compressing separator runs."""
from datastructures import split_bytes, split_bytes_if


def main() raises:
    var row = StringSpan(",red,,blue,")
    var data = row.as_bytes()
    for part in split_bytes[16, True](data, 44):
        print(
            part.start,
            part.stop,
            String(from_utf8=data[part.start : part.stop]),
        )
    var sentence = StringSpan("a\t b  c")
    print(split_bytes_if[8, True](sentence.as_bytes()))
