"""Duplicate a subtree into the same array using pre-edit indices."""
from datastructures import JSONDocument, json_copy, json_pointer


def main() raises:
    var doc = JSONDocument('{"rows":[{"n":1},{"n":2}]}'.as_bytes())
    var changed = json_copy(doc, "/rows/1", "/rows/0")
    for i in range(3):
        var path = String("/rows/") + String(i) + "/n"
        print(changed.text(json_pointer(changed, path)))
