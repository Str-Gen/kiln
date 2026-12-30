"""Blend local equalizers including a partial rightmost tile."""

from datastructures import GrayView, equalize_adaptive


def main() raises:
    var scene: List[UInt8] = [
        1,
        3,
        7,
        90,
        90,
        1,
        4,
        8,
        90,
        100,
        1,
        4,
        9,
        92,
        101,
        2,
        4,
        9,
        92,
        105,
    ]
    var image = GrayView(Span(scene), 5, 4)
    print(equalize_adaptive[4](image, 3, 2, 8))
