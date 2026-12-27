from datastructures import VariantCollection


def main():
    var rows = VariantCollection[Int, String]()
    rows.append[1]("new")
    rows.append[0](7)
    rows.append[0](11)
    print(len(rows), rows.count[0](), rows.count[1]())
