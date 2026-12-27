from datastructures import m2m4_snr


def main() raises:
    var samples: List[Float64] = [-1, -3, 1, 3]
    var estimate = m2m4_snr(samples)
    print(estimate.ratio, estimate.decibels)
