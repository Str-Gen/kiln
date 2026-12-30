"""The notification callback must accept the converter's exact output type."""
from datastructures import on_option, IntegerField


def bad(values: List[Bool], defaulted: Bool):
    print(values, defaulted)


def main():
    _ = on_option("jobs", IntegerField[.int32](), bad)
