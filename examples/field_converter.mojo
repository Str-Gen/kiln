from datastructures import IntegerField, TrimmedField


def main():
    var converter = TrimmedField(IntegerField[.int32]())
    print(converter.value_or(StringSpan("  30 ").as_bytes(), -1))
    print(converter.value_or(StringSpan("missing").as_bytes(), -1))
