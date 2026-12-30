from datastructures import RealInterval, interval_tanh


def main():
    var y = interval_tanh(RealInterval(20, 1000))
    print("saturation bracket", y.lower(), y.upper())
