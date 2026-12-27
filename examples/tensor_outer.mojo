from datastructures import MultiArray, tensor_outer


def main() raises:
    var a = MultiArray[Float64, 1]([2], [2, 3])
    var b = MultiArray[Float64, 1]([3], [1, 2, 4])
    var result = tensor_outer(a.view(), b.view())
    print(result.storage())
