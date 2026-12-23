"""Calculate finite-sample summaries without changing the observation order."""

from datastructures import (
    spearman_correlation,
    autocorrelation,
    sample_median_mad,
    population_shape,
)


def main() raises:
    var data: List[Float64] = [3, 9, 1, 2, 7, 0]
    var (median, mad) = sample_median_mad(data)
    print(median, mad)  # 2.5 2.0
    var symmetric: List[Float64] = [-1, 0, 1]
    var (skewness, excess) = population_shape(symmetric)
    print(skewness, excess)  # 0.0 -1.5
    print(autocorrelation(symmetric, 2))  # [1.0, 0.0, -0.5]
    var votes: List[Float64] = [0, 1, 1, 2]
    var penalties: List[Float64] = [7, 4, 4, 1]
    print(spearman_correlation(votes, penalties))  # -1.0
