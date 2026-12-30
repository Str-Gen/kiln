"""Unequal arities cannot silently discard trailing fields."""

from datastructures import tuple_pairs


def main() raises:
    var a = (1, 2)
    var b = (3, 4, 5)

    def visit[i: Int](x: type_of(a).Ts[i], y: type_of(b).Ts[i]) raises:
        print(x, y)

    tuple_pairs(a, b, visit)
