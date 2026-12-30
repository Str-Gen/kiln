"""Build ordered XML using the ordinary property-tree editing API."""
from datastructures import PropertyTree, write_property_xml


def main() raises:
    var tree = PropertyTree()
    var note = tree.append(tree.root(), "note")
    var attrs = tree.append(note, "<xmlattr>")
    _ = tree.append(attrs, "from", "A & B")
    _ = tree.append(note, "<xmltext>", "one < two")
    print(write_property_xml[32](tree, declaration=False))
