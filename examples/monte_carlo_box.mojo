from datastructures import MT19937, monte_carlo_box


def main() raises:
    def height(p: Array[Float64, 2]) -> Float64:
        return p[0] + p[1] * p[1]

    var engine = MT19937(260)
    var lo: Array[Float64, 2] = [0, 0]
    var hi: Array[Float64, 2] = [1, 1]
    var estimate = monte_carlo_box(height, lo, hi, engine, samples=16384)
    print(estimate.value, estimate.standard_error, estimate.evaluations)
