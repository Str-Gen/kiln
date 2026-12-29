"""An out-of-range hash hook is a compile-time error."""

from datastructures import HashNode


def main():
    var row = HashNode(1, 2)
    print(row.linked[1]())
