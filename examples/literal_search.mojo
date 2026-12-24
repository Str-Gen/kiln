"""Share a literal pattern across a search and a split."""
from datastructures import BoyerMoorePattern, literal_matches, split_literal


def main() raises:
    var fields = StringSpan("red::green::::blue::").as_bytes()
    var separator = BoyerMoorePattern("::")
    var matches = literal_matches[16](fields, separator)
    print("first separator", next(matches))
    for field in split_literal[16](fields, separator):
        print(field, String(from_utf8=fields[field.start : field.stop]))
