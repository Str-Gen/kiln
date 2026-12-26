from datastructures import crest_factor, oracle_snr


def main() raises:
    var signal: List[Float64] = [1, -1, 1, -1]
    var received: List[Float64] = [1.5, -0.5, 1.5, -0.5]
    var snr = oracle_snr[4](signal, received)
    print(snr.ratio, snr.decibels)
    print(crest_factor[4](signal))
