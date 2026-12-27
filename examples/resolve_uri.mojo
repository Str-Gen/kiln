"""Resolve a sibling page, an explicit empty query and a fragment."""
from datastructures import resolve_uri


def main() raises:
    var base = String("https://example.org/ref/part/one?print")
    for item in ["../index", "?", "#table"]:
        print(resolve_uri(base.as_bytes(), item.as_bytes()))
