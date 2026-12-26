from std.collections import ImmSpan
from datastructures import (
    split_bytes,
    IntegerField,
    convert_column,
    require_column,
)


def main() raises:
    var row = StringSpan("16,4,,8").as_bytes()
    var fields = split_bytes(row, 44)
    var values = convert_column(row, fields, IntegerField[.int32]())
    for item in values:
        if item:
            print(item.value())
        else:
            print("missing")
    print(require_column(row, ImmSpan(fields)[:2], IntegerField[.int32]()))
