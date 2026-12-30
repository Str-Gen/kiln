"""A borrowed join prevents moving either source until the final access."""

from datastructures import tuple_join


def main():
    var left = (String("one"), 2)
    var right = (3, 4)
    var view = tuple_join(left, right)
    var moved = left^
    print(view[0], moved[0])
