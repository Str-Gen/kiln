"""A borrowed join prevents moving either source until the final access."""

from datastructures import tuple_join


def main():
    var left = (1, 2)
    var right = (String("three"), 4)
    var view = tuple_join(left, right)
    var moved = right^
    print(view[2], moved[0])
