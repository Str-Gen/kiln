"""Condition a change on the document's current revision."""

from datastructures import JSONDocument, JSONEdit, json_apply, json_test


def main() raises:
    var doc = JSONDocument('{"rev":1}'.as_bytes())
    var old = JSONDocument("1.0".as_bytes())
    var new = JSONDocument("2".as_bytes())
    var edits = List[JSONEdit]()
    edits.append(JSONEdit.test("/rev", old^))
    edits.append(JSONEdit.replace("/rev", new.copy()))
    var result = json_apply(doc, edits)
    print(json_test(result, "/rev", new))
