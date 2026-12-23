"""Replay supplied draws without global RNG state."""

from datastructures import (
    leave_one_out,
    bootstrap_interval,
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

    var data: List[Float64] = [1, 5]
    var indices: List[Int] = [0, 0, 0, 1, 1, 0, 1, 1]

    def mean(a: List[Float64]) -> Float64:
        return (a[0] + a[1]) / 2

    print(bootstrap_interval(data, indices, mean, 0.25, 0.75))

    data.append(6)
    for result in leave_one_out(data):
        print(result.mean, result.variance)
