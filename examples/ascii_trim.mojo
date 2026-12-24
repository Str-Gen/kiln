"""Borrow the contents of a padded field without copying."""
from datastructures import trim_ascii


def main():
    var field = StringSpan(" \t  red green \r\n")
    var inner = trim_ascii[16](field.as_bytes())
    # SAFETY: the source is UTF-8 and trimming removes ASCII bytes only.
    print(StringSpan(unsafe_from_utf8=inner))
