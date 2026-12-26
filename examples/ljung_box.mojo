"""Check residual autocorrelation after fitting one parameter."""

from datastructures import ljung_box


def main() raises:
    var errors: List[Float64] = [0.5, -1, 0.5, 2, -1, -0.5, 0.5, -1, 2, -0.5]
    var result = ljung_box[4](errors, 4, 1)
    print(result.lags, result.degrees_of_freedom)
    print(result.statistic, result.p_value)
