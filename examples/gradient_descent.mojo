from datastructures import gradient_descent_step


def main() raises:
    var x: List[Float64] = [3, -4, 1]
    var g: List[Float64] = [6, -8, 2]
    print(gradient_descent_step[4](x, g, 0.25))
