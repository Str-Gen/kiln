"""Read a number and leave its delimiter for the enclosing grammar."""
from datastructures import parse_integer


def main() raises:
    var field = StringSpan("-7f0A;next").as_bytes()
    var value, consumed = parse_integer[DType.int32, 8](field, 16)
    print(value, consumed)
    print(parse_integer[DType.uint64](StringSpan("zz").as_bytes(), 36)[0])
