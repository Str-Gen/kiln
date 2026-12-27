from datastructures import TimeOfDay


def main() raises:
    var last = TimeOfDay(23, 59, 59, 999999)
    var (days, midnight) = last.shift(1)
    print(days, midnight.hour(), midnight.minute())
    print(last - midnight)
