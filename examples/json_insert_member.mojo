"""Add a member with a slash in its decoded name."""
from datastructures import JSONDocument, json_insert_member, json_pointer


def main() raises:
    var doc = JSONDocument(StringSpan('{"rates":{"EUR":1}}').as_bytes())
    var value = JSONDocument(StringSpan("0.5").as_bytes())
    var updated = json_insert_member(doc, "/rates/unit~1hour", value)
    print(updated.key(json_pointer(updated, "/rates"), 1))
    print(updated.text(json_pointer(updated, "/rates/unit~1hour")))
