from datastructures import TickDuration, RoundEven


def main() raises:
    var frames = TickDuration[1001, 30000](120)
    var milliseconds = frames.convert[1, 1000, RoundEven]()
    print(milliseconds.count())
    print(TickDuration[1, 2](-3).convert[1, 1, RoundEven]().count())
