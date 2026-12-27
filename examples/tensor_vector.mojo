from datastructures import MultiArray, tensor_times_vector


def main() raises:
    var a = MultiArray[Float64, 3]([3, 2, 4], fill=1)
    var x: List[Float64] = [1, -2, 4]
    var y = tensor_times_vector[4](a.view(), 0, x)
    print(y[0, 0], y.extent(1))
