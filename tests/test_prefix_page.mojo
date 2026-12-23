from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import RadixMap, prefix_page


def _less(a: List[UInt8], b: List[UInt8]) -> Bool:
    for j in range(min(len(a), len(b))):
        if a[j] != b[j]:
            return a[j] < b[j]
    return len(a) < len(b)


def _want(
    model: Dict[List[UInt8], Int],
    p: List[UInt8],
    after: Optional[List[UInt8]],
    n: Int,
) -> List[List[UInt8]]:
    var keys = List[List[UInt8]]()
    for key in model.keys():
        if len(key) < len(p) or (after and not _less(after.value(), key)):
            continue
        var has_prefix = True
        for i in range(len(p)):
            if key[i] != p[i]:
                has_prefix = False
                break
        if has_prefix:
            keys.append(key.copy())
    sort[stable=True](keys, _less)
    while len(keys) > n:
        _ = keys.pop()
    return keys^


def test_all_binary_prefix_cursor_and_page_combinations() raises:
    var t = RadixMap[Int]()
    var model = Dict[List[UInt8], Int]()
    var options = List[List[UInt8]]()
    for n in range(5):
        for mask in range(1 << n):
            var key = List[UInt8]()
            for i in range(n):
                key.append(UInt8(((mask >> i) & 1) * 255))
            if (n + mask) % 3 != 1:
                _ = t.insert(key, mask)
                model[key.copy()] = mask
            options.append(key^)
    for p in options:
        for i in range(-1, len(options)):
            var after = Optional[List[UInt8]]()
            if i >= 0:
                after = Optional(options[i].copy())
            for n in [0, 1, 2, 7, Int.max]:
                assert_equal(
                    prefix_page(t, p, after, n), _want(model, p, after, n)
                )


def test_seeded_mutations_and_full_pagination() raises:
    var t = RadixMap[Int]()
    var model = Dict[List[UInt8], Int]()
    var seed = UInt64(8401)
    var cursor = Optional[List[UInt8]]()
    for i in range(1536):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32)
        var key = List[UInt8]()
        for j in range((x >> 12) % 9):
            key.append(UInt8((x >> (j * 3)) & 7))
        if i % 3:
            if t.insert(key, i):
                model[key.copy()] = i
        else:
            assert_equal(t.erase(key), key in model)
            if key in model:
                _ = model.pop(key)
        var p = List[UInt8]()
        p.extend(key[: min(len(key), (x >> 24) % 4)])
        var limit = 1 + x % 13
        var got = prefix_page(t, Span(p), cursor, limit)
        assert_equal(got, _want(model, p, cursor, limit))
        if len(got):
            cursor = Optional(got[len(got) - 1].copy())
        else:
            cursor = None
    for limit in [1, 2, 3, 7, 17, 64, 2048]:
        cursor = None
        var all = List[List[UInt8]]()
        while True:
            var got = prefix_page(t, [], cursor, limit)
            if not len(got):
                break
            assert_true(len(got) <= limit)
            cursor = Optional(got[len(got) - 1].copy())
            all.extend(got^)
            assert_true(len(all) <= len(t))
        assert_equal(all, _want(model, [], None, Int.max))


def test_cursor_survives_erase_and_collapse() raises:
    var t = RadixMap[Int]()
    var keys: List[List[UInt8]] = [
        [],
        [1, 2],
        [1, 2, 0],
        [1, 2, 1],
        [1, 3],
        [2],
    ]
    for k in keys:
        _ = t.insert(k, 0)
    var got = prefix_page(t, [1], None, 2)
    assert_equal(got, [[1, 2], [1, 2, 0]])
    var cursor = Optional(got[1].copy())
    _ = t.erase([1, 2])
    _ = t.erase([1, 2, 0])
    _ = t.erase([1, 2, 1])
    _ = t.insert([1, 1], 1)
    _ = t.insert([1, 2, 0, 9], 1)
    _ = t.insert([1, 2, 0], 7)
    assert_equal(prefix_page(t, [1], cursor, 20), [[1, 2, 0, 9], [1, 3]])
    t.clear()
    assert_equal(got, [[1, 2], [1, 2, 0]])
    assert_equal(len(prefix_page(t, [], cursor, 3)), 0)
    with assert_raises():
        _ = prefix_page(t, [], None, -1)


def test_cursor_and_prefix_both_inside_a_long_label() raises:
    var t = RadixMap[String]()
    var stem = List[UInt8](length=65537, fill=42)
    var a = stem.copy()
    a.append(1)
    var b = stem.copy()
    b.append(3)
    _ = t.insert(a, "a")
    _ = t.insert(b, "b")
    _ = t.insert([43], "c")
    var cursor = Optional(stem.copy())
    var got = prefix_page(t, stem[:2], cursor, 10)
    assert_equal(len(got), 2)
    assert_equal(got[0], a)
    assert_equal(got[1], b)
    cursor.value().append(2)
    assert_equal(prefix_page(t, stem[:42], cursor, 1)[0], b)
    cursor.value()[65535] = 41
    assert_equal(prefix_page(t, stem[:42], cursor, 1)[0], a)
    cursor.value()[65535] = 43
    assert_equal(len(prefix_page(t, stem[:42], cursor, 1)), 0)
    assert_equal(prefix_page(t, [], cursor, 1)[0], [43])
    got[0][0] = 99
    assert_equal(t.get(a).value(), "a")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
