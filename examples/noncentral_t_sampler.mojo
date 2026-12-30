from datastructures import MT19937, NoncentralTSampler


def main() raises:
    var stream = MT19937(7)
    var shifted = NoncentralTSampler(12, -1.25)
    print("shifted t statistic", shifted.sample(stream))
    var normals: List[Float64] = [0.25, 0, -0.5, 1, -1]
    var scales: List[Float64] = [12, 9, 15, 8, 24]
    print("same scenarios", shifted.from_standards(normals, scales))
