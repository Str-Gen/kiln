from datastructures import MultiArray, TensorView, pack_tensor


def main() raises:
    var pixels = MultiArray[Float64, 3]([1, 3, 4], fill=0, padding=1)
    var tile = pixels.view().slice([0, 0, 1], [1, 3, 2], [1, 1, 2])
    var swapped = tile.permuted([0, 2, 1])
    swapped[0, 1, 2] = 9
    print(pack_tensor[2](swapped))
    print(pixels[0, 2, 3])
