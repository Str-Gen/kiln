"""Use proleptic Gregorian dates without a time zone."""

from datastructures import GregorianDate


def main() raises:
    var leap = GregorianDate(2024, 2, 29)
    var tomorrow = GregorianDate(serial=leap.serial() + 1)
    print(tomorrow.year(), tomorrow.month(), tomorrow.day())  # 2024 3 1
    var iso = GregorianDate(2021, 1, 3).iso_week()
    print(iso.year, iso.week, iso.weekday)  # 2020 53 7
    var end = leap.shift_months(1, preserve_end=True)
    print(end.month(), end.day())  # 3 31
    var date = GregorianDate("1999-12-31")
    print(GregorianDate(serial=date.serial() + 1))  # 2000-01-01
