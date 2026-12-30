"""Select the word cat without changing longer names."""

from datastructures import ByteRegex


def main() raises:
    var words = ByteRegex("\\b(cat)\\b")
    var text = words.replace_groups("cat cat2 cat_cat cat!", "[$1]")
    print(String(unsafe_from_utf8=Span(text)))
