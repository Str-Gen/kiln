"""Checked scalar arithmetic using the public package."""

from datastructures import (
    CompensatedSum,
)


def main() raises:
    var a = CompensatedSum()
    var b = CompensatedSum()
    a.add(-1e20)
    b.add(1e20)
    b.add(1)
    a.merge(b)
    print(a.value())
