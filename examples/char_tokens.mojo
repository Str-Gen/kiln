"""Drop whitespace and keep punctuation as separate tokens."""
from datastructures import ByteSeparators, char_tokens


def main() raises:
    var line = StringSpan(" x + y, z ").as_bytes()
    var policy = ByteSeparators(
        StringSpan(" \t").as_bytes(), StringSpan("+,").as_bytes()
    )
    for word in char_tokens[16](line, policy^):
        print(word, String(from_utf8=line[word.start : word.stop]))
