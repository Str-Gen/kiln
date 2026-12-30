"""Merge settings without changing the saved configuration."""
from datastructures import JSONDocument, json_merge_patch, json_pointer


def main() raises:
    var saved = JSONDocument(
        '{"ui":{"font":"serif","size":12},"debug":true}'.as_bytes()
    )
    var patch = JSONDocument('{"ui":{"size":14},"debug":null}'.as_bytes())
    var preview = json_merge_patch(saved, patch)
    print(preview.text(json_pointer(preview, "/ui/font")))
    print(preview.text(json_pointer(preview, "/ui/size")))
    print(saved.text(json_pointer(saved, "/ui/size")))
