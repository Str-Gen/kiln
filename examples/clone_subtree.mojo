"""Extract a standalone configuration with independent positions."""

from datastructures import PropertyTree, PropertyPath


def main() raises:
    var config = PropertyTree()
    var editor = config.append(config.root(), "editor")
    _ = config.append(editor, "font", "mono")
    var local = config.clone_subtree(editor)
    _ = config.erase(editor)
    print(local.get(PropertyPath("font")).value(), len(config))
