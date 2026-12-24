from datastructures import linear_regression


def main() raises:
    var times: List[Float64] = [0, 1, 2, 3, 4]
    var distances: List[Float64] = [2, 5, 8, 11, 14]
    var line = linear_regression[4](times, distances)
    print(line.intercept, line.slope, line.r_squared)
    print(line.predict(7))
