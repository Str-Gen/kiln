"""A joint view has no field at its combined length."""

from datastructures import tuple_join


def main():
    var pair = (1, 2)
    var view = tuple_join(pair, pair)
    print(view[4])
