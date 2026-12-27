from datastructures import PSquareQuantiles


def main() raises:
    var probabilities: List[Float64] = [0.25, 0.5, 0.75]
    var quartiles = PSquareQuantiles(probabilities)
    for i in range(1, 102):
        quartiles.update(Float64(i))
    for i in range(len(quartiles)):
        print(quartiles.probability(i), quartiles.estimate(i))
