from datastructures import VariableHistogram


def main() raises:
    var latency = VariableHistogram([0.0, 1.0, 5.0, 50.0])
    latency.fill(1)
    latency.fill(50)
    print(latency[1], latency.overflow())
