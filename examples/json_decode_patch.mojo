"""Apply a detached patch decoded from ordinary JSON."""

from datastructures import JSONDocument, json_decode_patch, json_apply


def main() raises:
    var doc = JSONDocument('{"rows":[3]}'.as_bytes())
    var commands = json_decode_patch(
        '[{"op":"test","path":"/rows/0","value":3},'
        '{"op":"add","path":"/rows/-","value":4}]'
    )
    var result = json_apply(doc, commands)
    print(result.child_count(result.member(0, "rows")))
