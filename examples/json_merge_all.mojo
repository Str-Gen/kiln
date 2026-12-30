"""A deletion followed by a fresh value under the same name."""
from datastructures import JSONDocument, json_merge_all


def main() raises:
    var saved = JSONDocument('{"cache":{"obsolete":1},"user":"Sam"}'.as_bytes())
    var steps = List[JSONDocument]()
    steps.append(JSONDocument('{"cache":null}'.as_bytes()))
    steps.append(JSONDocument('{"cache":{"ttl":60}}'.as_bytes()))
    var final = json_merge_all(saved, steps)
    print(final.key(0, 0), final.key(0, 1))
    print(final.child_count(final.member(0, "cache")))
