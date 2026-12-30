"""Encode a guarded update with a plain escaped pointer."""

from datastructures import JSONDocument, JSONEdit, json_encode_patch


def main() raises:
    var plan = List[JSONEdit]()
    plan.append(JSONEdit.test("/a~1b", JSONDocument("1.0".as_bytes())))
    plan.append(JSONEdit.replace("/a~1b", JSONDocument("2".as_bytes())))
    print(json_encode_patch[16](plan))
