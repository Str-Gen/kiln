"""Use world coordinates on a padded rectangular tile."""

from datastructures import IndexedTensorView, MultiArray


def main() raises:
    var tile = MultiArray[Int, 2]([2, 3], fill=0, padding=1)
    var world = IndexedTensorView(tile.view(), [-4, 17])
    world[-3, 19] = 8
    var local = world.reindexed([1, 1])
    print(world.offset([-3, 19]), local[2, 3], tile[1, 2])
