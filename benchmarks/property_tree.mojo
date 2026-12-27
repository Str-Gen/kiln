"""Separate construction, lookup, projection and complete format conversions."""
from std.benchmark import black_box, keep
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import (
    PropertyTree,
    PropertyPath,
    read_property_ini,
    write_property_ini,
    JSONDocument,
    project_json,
    write_property_json,
)
from value_timing import header
from property_inputs import build, section, ini, json_data


def _measure(
    mode: Int, n: Int, width: Int, run: Some[def() raises -> Int]
) raises:
    var reps = max(2, 512 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(reps):
            var value = run()
            keep(value)
            checksum += value
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(
                mode,
                n,
                width,
                sample,
                reps,
                Float64(elapsed) / Float64(reps),
                checksum,
                sep=",",
            )


def _run(n: Int) raises:
    var tree = build(n)
    var a = ini(n)
    var b = json_data(n)
    var doc = JSONDocument(b.as_bytes())
    var paths = List[PropertyPath]()
    var expected = 0
    for i in range(n):
        paths.append(PropertyPath(section(i) + ".value"))
        expected += String(i * 17).byte_length()
    assert_equal(write_property_ini(tree), a)
    assert_equal(write_property_json(tree), b)
    assert_equal(write_property_ini(project_json(doc)), a)
    assert_equal(write_property_json(read_property_ini(a)), b)

    def construct() raises {n} -> Int:
        var t = build(black_box(n))
        keep(t)
        return t.child_count(t.root())

    def clone() raises {tree} -> Int:
        var t = black_box(tree).copy()
        keep(t)
        return t.child_count(t.root())

    def query() raises {tree, paths} -> Int:
        var total = 0
        for path in black_box(paths):
            var result = black_box(tree).get(path)
            keep(result)
            total += result.value().byte_length()
        return total

    def parse_ini() raises {a} -> Int:
        var t = read_property_ini(black_box(a))
        keep(t)
        return t.child_count(t.root())

    def write_ini() raises {tree} -> Int:
        var s = write_property_ini(black_box(tree))
        keep(s)
        return s.byte_length()

    def parse_json() raises {b} -> Int:
        var t = project_json(JSONDocument(black_box(b).as_bytes()))
        keep(t)
        return t.child_count(t.root())

    def write_json() raises {tree} -> Int:
        var s = write_property_json(black_box(tree))
        keep(s)
        return s.byte_length()

    def project() raises {doc} -> Int:
        var t = project_json(black_box(doc))
        keep(t)
        return t.child_count(t.root())

    assert_equal(query(), expected)
    _measure(0, n, 1, construct)
    _measure(1, n, 1, clone)
    _measure(2, n, 1, query)
    _measure(3, n, 1, parse_ini)
    _measure(4, n, 1, write_ini)
    _measure(5, n, 1, parse_json)
    _measure(6, n, 1, write_json)
    _measure(7, n, 1, project)


def _strings(n: Int, escaped: Bool) raises:
    var text = String()
    for _ in range(n):
        text.write("abcdefghijklmno")
        text.write("\n" if escaped else "p")
    var tree = PropertyTree()
    _ = tree.append(tree.root(), "value", text)
    var expected = write_property_json(tree)
    comptime for w in [1, 8, 16, 32, 64]:
        assert_equal(write_property_json[w](tree), expected)

        def output() raises {tree} -> Int:
            var s = write_property_json[w](black_box(tree))
            keep(s)
            return s.byte_length()

        _measure(9 if escaped else 8, n, w, output)


def main() raises:
    header()
    for n in [7, 67, 509]:
        _run(n)
        _strings(n, False)
        _strings(n, True)
