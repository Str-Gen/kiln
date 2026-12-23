"""Edit arbitrary bytes without rewriting either input stream."""

from datastructures import PieceTable


def main() raises:
    var doc = PieceTable([10, 20, 30, 40])
    doc.insert(2, [0, 255])
    doc.replace(1, 4, [99])
    doc.erase(2, 3)
    print(doc.to_list())
    print(doc.original_size(), doc.added_size(), doc.piece_count())
