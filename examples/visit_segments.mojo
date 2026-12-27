from datastructures import VariantCollection, on_segment


def show_number(n: Int):
    print("number", n)


def show_label(label: String):
    print("label", label)


def main():
    var rows = VariantCollection[Int, String]()
    rows.append[1]("open")
    rows.append[0](21)
    rows.visit(on_segment(show_number), on_segment(show_label))
