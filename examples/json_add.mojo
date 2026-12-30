"""Add to an array or update a member in a fresh document."""
from datastructures import JSONDocument, json_add, json_pointer


def main() raises:
    var doc = JSONDocument('{"a/b":[],"version":1}'.as_bytes())
    var entry = JSONDocument('{"n":3}'.as_bytes())
    var expanded = json_add(doc, "/a~1b/-", entry)
    var next = json_add(expanded, "/version", JSONDocument("2".as_bytes()))
    print(next.text(json_pointer(next, "/a~1b/0/n")))
    print(next.text(json_pointer(next, "/version")))
