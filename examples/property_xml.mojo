"""Read ordered content and an entity-decoded attribute."""
from datastructures import read_property_xml


def main() raises:
    var tree = read_property_xml("<note from='A &amp; B'>one<b/>two</note>")
    var note = tree.child(tree.root(), 0)
    var attrs = tree.find(note, "<xmlattr>").value().copy()
    print(tree.value(tree.child(attrs, 0)))
    for i in range(1, tree.child_count(note)):
        var child = tree.child(note, i)
        print(tree.key(child), tree.value(child))
