"""Replace nonoverlapping occurrences in arbitrary bytes."""
from datastructures import replace_bytes, BoyerMoorePattern


def main() raises:
    var key = BoyerMoorePattern("aba")
    var data = StringSpan("ababa").as_bytes()
    var result = replace_bytes[16](data, key, StringSpan("X").as_bytes())
    print(String(from_utf8=Span(result)))
    var payload: List[UInt8] = [1, 0, 0, 2, 255]
    var pattern: List[UInt8] = [0]
    var value: List[UInt8] = [128]
    print(replace_bytes[8](payload, pattern, value))
