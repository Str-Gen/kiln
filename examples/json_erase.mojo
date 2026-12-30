"""Drop an obsolete entry and look up a survivor in the returned tree."""
from datastructures import JSONDocument, json_erase, json_pointer


def main() raises:
    var doc = JSONDocument(
        StringSpan('{"tasks":[{"id":2},{"id":5}]}').as_bytes()
    )
    var current = json_erase(doc, "/tasks/0")
    print(current.text(json_pointer(current, "/tasks/0/id")))
