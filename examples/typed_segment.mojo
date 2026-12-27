from datastructures import VariantCollection


def main():
    var rows = VariantCollection[String, Int]()
    rows.append[0]("chairs")
    rows.append[1](12)
    var counts = rows.segment[1]()
    counts[0] += 3
    print(rows.segment[0]()[0], rows.segment[1]()[0])
