"""Project JSON into text values in their source order."""
from datastructures import (
    JSONDocument,
    JSONDuplicates,
    project_json,
    write_property_json,
)


def main() raises:
    var text = String('{"value":1.20,"value":null,"labels":["A","B"]}')
    var doc = JSONDocument(text.as_bytes(), duplicates=JSONDuplicates.preserve)
    var tree = project_json(doc)
    print(write_property_json(tree))
