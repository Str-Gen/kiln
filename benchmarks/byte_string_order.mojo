"""Stable order creation from an immutable table of raw byte strings."""
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from datastructures import byte_string_order
from radix_inputs import byte_keys
from timing import header, measure


def _score(x: List[UInt8]) -> Int:
    if not x:
        return 0
    return len(x) + 17 * Int(x[0]) + Int(x[len(x) - 1])


def _sample[width: Int](keys: ImmSpan[List[UInt8], _], mode: Int):
    def operation(_iteration: Int) {keys} -> Int:
        var data = black_box(keys)
        var n = len(data)
        var order: List[Int]
        comptime if width == 0:
            order = List[Int](capacity=n)
            for i in range(n):
                order.append(i)

            def before(i: Int, j: Int) {data} -> Bool:
                for p in range(min(len(data[i]), len(data[j]))):
                    if data[i][p] != data[j][p]:
                        return data[i][p] < data[j][p]
                return len(data[i]) < len(data[j])

            sort[stable=True](order, before)
        else:
            order = byte_string_order[width](data)
        keep(order)
        return (
            _score(data[order[0]])
            + _score(data[order[n // 2]])
            + _score(data[order[n - 1]])
        )

    measure(
        String(mode),
        len(keys),
        String(width),
        max(2, 8192 // len(keys)),
        operation,
    )


def main():
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in range(5):
            var data = byte_keys(n, mode)
            comptime for width in [0, 1, 8, 16, 32, 64]:
                _sample[width](data, mode)
