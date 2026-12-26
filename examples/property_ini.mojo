"""Keep global settings and empty sections when editing INI."""
from datastructures import PropertyPath, read_property_ini, write_property_ini


def main() raises:
    var tree = read_property_ini("enabled=yes\n[server]\nport=80\n[local]\n")
    _ = tree.put(PropertyPath("server.port"), "8080")
    print(write_property_ini(tree), end="")
