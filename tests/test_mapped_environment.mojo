"""Custom names with ordered effects, holes, duplicates and callback errors."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import OptionKind, OptionSchema, OptionSource


def test_dict_mapping() raises:
    var s = OptionSchema()
    s.add("Data.Path", kind=OptionKind.composing)
    s.add("cache", kind=OptionKind.flag)
    var mapping: Dict[String, String] = {
        "": "Data.Path",
        "π": "Data.Path",
        "HOME": "Data.Path",
        "FAST": "cache",
        "ignore": "",
    }
    var entries: List[Tuple[String, String]] = [
        ("HOME", "a"),
        ("π", "b"),
        ("ignore", "c"),
        ("FAST", "yes"),
        ("", "d"),
        ("OTHER", "e"),
        ("HOME", "f"),
    ]
    var seen = List[String]()

    def lookup(name: String) {mapping, mut seen} -> Optional[String]:
        seen.append(name.copy())
        return mapping.get(name)

    var result = s.environment(entries, map_name=lookup)
    assert_equal(len(seen), len(entries))
    for i in range(len(seen)):
        assert_equal(seen[i], entries[i][0])
    entries.clear()
    mapping.clear()
    assert_equal(len(result), 5)
    var positions = [0, 1, 3, 4, 6]
    for i in range(5):
        assert_equal(result[i].position, positions[i])
    var sources = List[OptionSource]()
    sources.append(result^)
    var values = s.resolve(sources)
    assert_equal(values.value("cache"), "1")
    assert_equal(values.count("Data.Path"), 4)
    for i in range(4):
        var wanted: List[String] = ["a", "b", "d", "f"]
        assert_equal(values.value("Data.Path", i), wanted[i])


def test_failure_boundaries() raises:
    var s = OptionSchema()
    s.add("mode", "m")
    s.add("flag", kind=OptionKind.flag)
    var entries = List[Tuple[String, String]]()
    for i in range(12):
        entries.append((String(i), String("bad")))
    for mode in range(4):
        for stop in range(12):
            var calls = 0

            def mapper(
                name: String,
            ) raises {mode, stop, mut calls} -> Optional[String]:
                if String(calls) != name:
                    raise Error("out of order")
                calls += 1
                if calls - 1 != stop:
                    return String("mode")
                if mode == 0:
                    raise Error("mapper stopped")
                if mode == 1:
                    return String("Mode")
                if mode == 2:
                    return String("m")
                return String("flag")

            if mode == 0:
                with assert_raises(contains="mapper stopped"):
                    _ = s.environment(entries, map_name=mapper)
            elif mode == 3:
                with assert_raises(contains="invalid_flag"):
                    _ = s.environment(entries, map_name=mapper)
            else:
                with assert_raises(contains="unknown_option"):
                    _ = s.environment(entries, map_name=mapper)
            assert_equal(calls, stop + 1)


def test_empty() raises:
    var entries = List[Tuple[String, String]]()

    def reject(name: String) raises -> Optional[String]:
        raise Error(name)

    assert_equal(len(OptionSchema().environment(entries, map_name=reject)), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
