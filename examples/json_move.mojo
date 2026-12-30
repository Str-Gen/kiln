"""Resolve a destination index after removing the source element."""
from datastructures import JSONDocument, json_move, json_pointer


def main() raises:
    var doc = JSONDocument('["build","test","package"]'.as_bytes())
    var changed = json_move(doc, "/0", "/2")
    for i in range(3):
        print(changed.text(json_pointer(changed, String("/") + String(i))))
