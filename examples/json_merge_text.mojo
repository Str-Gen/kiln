"""Apply a small wire patch and keep untouched number spellings."""
from datastructures import JSONDocument, json_merge_patch


def main() raises:
    var base = JSONDocument('{"price":4.50,"stock":3}'.as_bytes())
    var updated = json_merge_patch(base, '{"stock":2}')
    print(updated.text(updated.member(0, "price")))
    print(updated.text(updated.member(0, "stock")))
