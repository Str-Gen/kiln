from datastructures import logit_many


def main() raises:
    var probabilities: List[Float64] = [0.01, 0.25, 0.5, 0.75, 0.99]
    print(logit_many[4](probabilities))
