"""Read a bottom-up tile in display order without moving pixels."""

from datastructures import IndexedTensorView, TensorView, pack_tensor
from std.collections import MutSpan


def main() raises:
    var data: List[Int32] = [4, 5, 6, 0, 1, 2, 3, 0]
    var tile = TensorView[Int32, 2, _](MutSpan(data), [2, 3], padding=1)
    var screen = IndexedTensorView(tile, [10, 20]).reversed(0)
    screen[10, 20] = 9
    print(screen.stride(0), pack_tensor[2](screen.zero_based()))
