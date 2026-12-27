from datastructures import MultiArray, tensor_contract


def main() raises:
    var a = MultiArray[Float64, 3]([2, 3, 4], fill=1)
    var b = MultiArray[Float64, 3]([4, 3, 5], fill=2)
    var y = tensor_contract[4](a.view(), b.view(), [1, 2], [1, 0])
    print(y.extent(0), y.extent(1), y[0, 0])
