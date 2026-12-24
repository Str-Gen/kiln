"""Read repeated two-byte and three-byte fields, including a short tail."""
from datastructures import offset_tokens


def main() raises:
    var data = StringSpan("A0100B2200C7").as_bytes()
    var lengths: List[Int] = [2, 3]
    for field in offset_tokens[4](data, lengths):
        print(field, String(from_utf8=data[field.start : field.stop]))
