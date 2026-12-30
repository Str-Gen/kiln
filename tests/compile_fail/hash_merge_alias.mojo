"""A source cannot also be its mutable merge destination."""
from datastructures import HashMap


def main() raises:
    var source = HashMap[Int, Int]()
    _ = source.merge(source)
