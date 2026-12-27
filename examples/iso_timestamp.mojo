from datastructures import CivilTimestamp


def main() raises:
    var value = CivilTimestamp("20000229T143015.125")
    print(value)
    print(value.isoformat(digits=3))
    print(value.isoformat(basic=True, digits=0))
