"""Calculate finite-sample summaries without changing the observation order."""

from datastructures import sample_median_mad


def main() raises:
    var data: List[Float64] = [3, 9, 1, 2, 7, 0]
    var (median, mad) = sample_median_mad(data)
    print(median, mad)  # 2.5 2.0
