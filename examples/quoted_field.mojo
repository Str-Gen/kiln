"""Protect embedded delimiters and escape characters."""
from datastructures import quote_field, unquote_field


def main() raises:
    var field = quote_field("it's ready", delimiter="'")
    print(field)
    print(unquote_field(field, delimiter="'"))
