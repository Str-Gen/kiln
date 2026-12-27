from datastructures import VariantCollection, on_segment


def main():
    var rows = VariantCollection[Int, String]()
    rows.append[0](3)
    rows.append[0](-5)
    rows.append[1]("")
    var removed = rows.remove_if(
        on_segment(lambda (x: Int) -> Bool: x < 0),
        on_segment(lambda (s: String) -> Bool: s.byte_length() == 0),
    )
    print(removed, len(rows))
