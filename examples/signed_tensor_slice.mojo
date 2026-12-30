"""Downsample a tile right to left while keeping rows in order."""

from datastructures import IndexedTensorView, MultiArray, pack_tensor


def main() raises:
    var tile = MultiArray[Int32, 2]([2, 7], fill=0)
    for i in range(len(tile)):
        tile.storage()[i] = Int32(i)
    var v = IndexedTensorView(tile.view(), [-1, 3])
    var odds = v.slice([-1, 8], [2, 3], [1, -2])
    print(pack_tensor[2](odds.zero_based()))
