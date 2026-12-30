"""Reuse an owned edit plan and publish only its final snapshot."""
from datastructures import JSONDocument, JSONEdit, json_apply, json_pointer


def main() raises:
    var doc = JSONDocument('{"rows":[3,4]}'.as_bytes())
    var steps = List[JSONEdit]()
    steps.append(JSONEdit.add("/rows/-", JSONDocument("5".as_bytes())))
    steps.append(JSONEdit.copy_from("/rows/1", "/selected"))
    steps.append(JSONEdit.move_from("/rows/0", "/rows/-"))
    var result = json_apply(doc, steps)
    print(result.text(json_pointer(result, "/selected")))
    print(result.text(json_pointer(result, "/rows/2")))
