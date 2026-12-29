"""A borrowed immutable dictionary cannot become a writable map."""
from datastructures import keyed_properties


def _wrong(table: Dict[Int, Int]) raises:
    var m = keyed_properties(table)
    m.put(0, 1)


def main() raises:
    _wrong(Dict[Int, Int]())
