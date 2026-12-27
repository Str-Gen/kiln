from datastructures import (
    CivilTimestamp,
    GregorianDate,
    TimeOfDay,
    TickDuration,
)


def main() raises:
    var start = CivilTimestamp(GregorianDate(2024, 2, 28), TimeOfDay(23, 45))
    var half_hour = TickDuration[60](30)
    var end = start.shift(half_hour.convert[1, 1000000]())
    print(end.date(), end.time().minute())
    print(end - start)
    print(CivilTimestamp(epoch_microseconds=-1).date())
