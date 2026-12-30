from datastructures import MT19937, NoncentralFSampler


def main() raises:
    var stream = MT19937(97)
    var alternative = NoncentralFSampler(3, 27, 8)
    var exceedances = 0
    for _ in range(4096):
        exceedances += Int(alternative.sample(stream) > 3)
    print("estimated fraction above 3", Float64(exceedances) / 4096)
