"""Read ordered INFO settings without flattening repeated keys."""
from datastructures import read_property_info, PropertyPath


def main() raises:
    var tree = read_property_info[32](
        "server production\n{\n  port 443\n  tag stable\n  tag public\n}\n"
    )
    var server = tree.resolve(PropertyPath("server")).value().copy()
    print(tree.value(server), tree.get(PropertyPath("server.port")).value())
    var second = tree.find(server, "tag", 1).value().copy()
    print(tree.value(second))
