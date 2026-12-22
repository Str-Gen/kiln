"""Replay supplied draws without global RNG state."""

from datastructures import (
    AliasSampler,
    Reservoir,
)


def main() raises:
    var r = Reservoir[Int](2)
    var choices: List[Int] = [2, 0, 1]
    var cursor = 0

    def draw(bound: Int) {choices, mut cursor} -> Int:
        var k = choices[cursor]
        cursor += 1
        return k

    for i in range(5):
        r.push(i, draw)
    print(r.take())

    var weights: List[Int] = [0, 5, 1]
    var table = AliasSampler(weights)
    print(table.total(), table.draw(0, 0), table.draw(2, 1))
