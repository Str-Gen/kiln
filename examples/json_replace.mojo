"""Update an escaped key without invalidating existing readers."""
from datastructures import JSONDocument, json_pointer, json_replace


def main() raises:
    var doc = JSONDocument(StringSpan('{"a/b":[1,2],"active":true}').as_bytes())
    var value = JSONDocument(StringSpan('{"count":3}').as_bytes())
    var changed = json_replace(doc, "/a~1b/0", value)
    print(doc.text(json_pointer(doc, "/a~1b/0")))
    print(changed.text(json_pointer(changed, "/a~1b/0/count")))
