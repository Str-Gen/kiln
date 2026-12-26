"""Equivalent INI, JSON and named tree workloads."""
from datastructures import PropertyTree


def section(i: Int) -> String:
    return String("section-") + String(i)


def ini(n: Int) -> String:
    var s = String("title=value\n")
    for i in range(n):
        s.write("[", section(i), "]\nvalue=", i * 17, "\nstate=ready\n")
    return s^


def json_data(n: Int) -> String:
    var s = String('{"title":"value"')
    for i in range(n):
        s.write(',"', section(i), '":{"value":"', i * 17, '","state":"ready"}')
    s.write("}")
    return s^


def build(n: Int) raises -> PropertyTree:
    var t = PropertyTree()
    var root = t.root()
    _ = t.append(root, "title", "value")
    for i in range(n):
        var c = t.append(root, section(i))
        _ = t.append(c, "value", String(i * 17))
        _ = t.append(c, "state", "ready")
    return t^
