from std.testing import (
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
    TestSuite,
)
from datastructures.byte_trie import ByteTrie


def starts_with(key: List[UInt8], prefix: List[UInt8]) -> Bool:
    if len(key) < len(prefix):
        return False
    for i in range(len(prefix)):
        if key[i] != prefix[i]:
            return False
    return True


def audit[T: Copyable & Deinitable](trie: ByteTrie[T]) raises:
    var seen = List[Bool](length=len(trie._nodes), fill=False)
    var pending: List[Int] = [0]
    var count = 0
    while len(pending):
        var node = pending.pop()
        assert_false(seen[node])
        seen[node] = True
        if trie._nodes[node].value:
            count += 1
        else:
            assert_true(node == 0 or trie._nodes[node].child != -1)
        var child = trie._nodes[node].child
        var previous = -1
        while child != -1:
            assert_equal(trie._nodes[child].parent, node)
            assert_true(Int(trie._nodes[child].label) > previous)
            previous = Int(trie._nodes[child].label)
            pending.append(child)
            child = trie._nodes[child].sibling
    assert_equal(count, len(trie))
    var free = trie._free
    while free != -1:
        assert_false(seen[free])
        seen[free] = True
        assert_false(Bool(trie._nodes[free].value))
        assert_equal(trie._nodes[free].child, -1)
        assert_equal(trie._nodes[free].parent, -1)
        free = trie._nodes[free].sibling
    for visited in seen:
        assert_true(visited)


def test_empty_prefixes_and_values() raises:
    var trie = ByteTrie[String]()
    var empty = List[UInt8]()
    var a: List[UInt8] = [0]
    var ab: List[UInt8] = [0, 255]
    var abc: List[UInt8] = [0, 255, 128]
    assert_false(empty in trie)
    assert_false(Bool(trie.get(empty)))
    assert_false(trie.erase(empty))
    assert_false(Bool(trie.longest_prefix_length(abc)))
    assert_equal(len(trie.keys_with_prefix(empty)), 0)
    assert_true(trie.insert(ab, "ab"))
    assert_true(trie.insert(empty, "root"))
    assert_true(trie.insert(a, "a"))
    assert_true(trie.insert(abc, "abc"))
    assert_false(trie.insert(ab, "duplicate"))
    assert_equal(trie.get(ab).value(), "ab")
    var keys = trie.keys_with_prefix(empty)
    assert_equal(len(keys), 4)
    assert_equal(keys[0], empty)
    assert_equal(keys[1], a)
    assert_equal(keys[2], ab)
    assert_equal(keys[3], abc)
    assert_equal(trie.longest_prefix_length(abc).value(), 3)
    assert_true(trie.erase(ab))
    assert_false(ab in trie)
    assert_true(abc in trie)
    assert_equal(trie.longest_prefix_length(ab).value(), 1)
    assert_true(trie.erase(a))
    assert_equal(trie.longest_prefix_length(ab).value(), 0)
    assert_true(trie.erase(empty))
    assert_false(Bool(trie.longest_prefix_length(ab)))
    assert_false(trie.erase(ab))
    audit(trie)
    assert_true(trie.erase(abc))
    assert_equal(len(trie), 0)
    audit(trie)
    var high_water = len(trie._nodes)
    assert_true(trie.insert(abc, "again"))
    assert_equal(len(trie._nodes), high_water)
    trie.clear()
    trie.clear()
    assert_equal(len(trie._nodes), 1)
    assert_true(trie.insert(empty, "new"))
    audit(trie)


def test_full_alphabet_and_ownership() raises:
    var trie = ByteTrie[List[Int]]()
    var empty = List[UInt8]()
    for i in range(255, -1, -1):
        var key: List[UInt8] = [UInt8(i), 0]
        var value: List[Int] = [i]
        assert_true(trie.insert(key, value.copy()))
        value[0] = -1
        key[0] = 0
    var keys = trie.keys_with_prefix(empty)
    for i in range(256):
        assert_equal(keys[i][0], UInt8(i))
        var value = trie.get(keys[i])
        assert_equal(value.value()[0], i)
        value.value()[0] = -1
        assert_equal(trie.get(keys[i]).value()[0], i)
    var clone = trie.copy()
    for i in range(0, 256, 2):
        assert_true(trie.erase(keys[i]))
        audit(trie)
    for i in range(255, 0, -2):
        assert_true(trie.erase(keys[i]))
        audit(trie)
    assert_equal(len(trie), 0)
    assert_equal(len(clone), 256)
    var moved = clone^
    moved.clear()
    assert_equal(len(keys), 256)
    assert_equal(keys[255][0], 255)


def test_long_keys() raises:
    var trie = ByteTrie[Int]()
    var key = List[UInt8](length=10000, fill=255)
    assert_true(trie.insert(key, 7))
    assert_equal(trie.get(key).value(), 7)
    var empty = List[UInt8]()
    var keys = trie.keys_with_prefix(empty)
    assert_equal(len(keys), 1)
    assert_equal(keys[0], key)
    assert_equal(trie.longest_prefix_length(key).value(), 10000)
    var clone = trie.copy()
    assert_true(trie.erase(key))
    audit(trie)
    assert_true(key in clone)
    clone.clear()


def check_model(
    trie: ByteTrie[Int], keys: List[List[UInt8]], values: List[Int]
) raises:
    var empty = List[UInt8]()
    var actual = trie.keys_with_prefix(empty)
    var count = 0
    for i in range(len(keys)):
        assert_equal(keys[i] in trie, values[i] != -1)
        if values[i] != -1:
            assert_equal(actual[count], keys[i])
            assert_equal(trie.get(keys[i]).value(), values[i])
            count += 1
        else:
            assert_false(Bool(trie.get(keys[i])))
    assert_equal(len(actual), count)
    assert_equal(len(trie), count)
    for prefix in keys:
        var matches = trie.keys_with_prefix(prefix)
        var matched = 0
        var longest = -1
        for i in range(len(keys)):
            if values[i] != -1:
                if starts_with(keys[i], prefix):
                    assert_equal(matches[matched], keys[i])
                    matched += 1
                if starts_with(prefix, keys[i]):
                    longest = max(longest, len(keys[i]))
        assert_equal(len(matches), matched)
        var found = trie.longest_prefix_length(prefix)
        assert_equal(Bool(found), longest != -1)
        if found:
            assert_equal(found.value(), longest)
    audit(trie)
    # The universe is sorted, so neighbors are the nearest stored indices.
    var least = -1
    for i in range(len(keys)):
        var after = trie.successor(keys[len(keys) - 1 - i])
        assert_equal(Bool(after), least != -1)
        if after:
            assert_equal(after.value().key, keys[least])
            assert_equal(after.value().value, values[least])
        if values[len(keys) - 1 - i] != -1:
            least = len(keys) - 1 - i
    var greatest = -1
    for i in range(len(keys)):
        var before = trie.predecessor(keys[i])
        assert_equal(Bool(before), greatest != -1)
        if before:
            assert_equal(before.value().key, keys[greatest])
            assert_equal(before.value().value, values[greatest])
        if values[i] != -1:
            greatest = i
    if count:
        assert_equal(trie.minimum().key, keys[least])
        assert_equal(trie.minimum().value, values[least])
        assert_equal(trie.maximum().key, keys[greatest])
        assert_equal(trie.maximum().value, values[greatest])
    else:
        with assert_raises():
            _ = trie.minimum()
        with assert_raises():
            _ = trie.maximum()


def test_textbook_names_and_ordered_ends() raises:
    var trie = ByteTrie[Int]()
    assert_false(trie.predecessor(List[UInt8]()))
    assert_false(trie.successor(List[UInt8]()))
    for i in range(256):
        assert_true(trie.insert([7, UInt8(255 - i)], 255 - i))
    assert_true(trie.insert([7], -1))
    assert_equal(trie.search([7, 9]).value(), 9)
    assert_false(trie.search([8]))
    assert_equal(trie.minimum().value, -1)
    assert_equal(trie.maximum().value, 255)
    var probe: List[UInt8] = [7, 9]
    assert_equal(trie.successor(Span(probe)).value().value, 10)
    assert_equal(trie.predecessor(Span(probe)).value().value, 8)
    assert_equal(trie.search(Span(probe)).value(), 9)
    assert_true(trie.delete(Span(probe)))
    assert_false(trie.delete(probe))
    assert_equal(trie.successor([7, 8, 255]).value().value, 10)
    assert_equal(trie.predecessor([7, 10]).value().value, 8)
    assert_equal(trie.predecessor([255]).value().value, 255)
    assert_equal(trie.predecessor([7, 0]).value().value, -1)
    assert_false(trie.predecessor([7]))
    assert_false(trie.successor([7, 255]))
    audit(trie)


def test_deterministic_model() raises:
    # Exhaustive lexicographically ordered universe over {0, 128, 255},
    # plus prefixes: a linear scan is independent of the trie algorithm.
    var keys = List[List[UInt8]]()
    keys.append(List[UInt8]())
    var alphabet: List[UInt8] = [0, 128, 255]
    for a in alphabet:
        var one: List[UInt8] = [a]
        keys.append(one^)
        for b in alphabet:
            var two: List[UInt8] = [a, b]
            keys.append(two^)
            for c in alphabet:
                var three: List[UInt8] = [a, b, c]
                keys.append(three^)
    var values = List[Int](length=len(keys), fill=-1)
    var trie = ByteTrie[Int]()
    var state = UInt64(20261005)
    for step in range(3000):
        state = state * UInt64(6364136223846793005) + UInt64(
            1442695040888963407
        )
        var index = Int((state >> 32) % UInt64(len(keys)))
        if state % 3 == 0:
            assert_equal(trie.erase(keys[index]), values[index] != -1)
            values[index] = -1
        else:
            assert_equal(trie.insert(keys[index], step), values[index] == -1)
            if values[index] == -1:
                values[index] = step
        if step % 17 == 0:
            check_model(trie, keys, values)
        if step % 499 == 0:
            var clone = trie.copy()
            trie.clear()
            check_model(clone, keys, values)
            trie = clone^
    check_model(trie, keys, values)


def test_optional_values_and_snapshot_allocation() raises:
    var trie = ByteTrie[Optional[Int]]()
    var empty = List[UInt8](capacity=100000)
    var deep = List[UInt8](length=4096, fill=0)
    var short: List[UInt8] = [255]
    assert_true(trie.insert(empty, Optional[Int]()))
    assert_true(trie.insert(deep, Optional[Int](42)))
    assert_true(trie.insert(short, Optional[Int]()))
    assert_true(empty in trie)
    var found = trie.get(empty)
    assert_true(Bool(found))
    assert_false(Bool(found.value()))
    var keys = trie.keys_with_prefix(empty)
    assert_equal(len(keys), 3)
    assert_equal(len(keys[0]), 0)
    assert_true(keys[0].capacity() <= 1)
    assert_equal(keys[1], deep)
    assert_equal(keys[2], short)
    assert_true(keys[2].capacity() <= 2)
    keys[2][0] = 128
    assert_true(short in trie)
    var clone = trie.copy()
    assert_true(trie.erase(deep))
    assert_equal(clone.get(deep).value().value(), 42)
    audit(trie)
    audit(clone)


def test_borrow_keys_as_byte_views() raises:
    var trie = ByteTrie[Int]()
    var backing: List[UInt8] = [255, 0, 128, 255]
    assert_true(trie.insert(backing[1:3], 7))
    assert_true(backing[1:3] in trie)
    ref value = trie.borrow_value(backing[1:3])
    value += 1
    assert_equal(trie.get(backing[1:3]).value(), 8)
    assert_equal(trie.longest_prefix_length(backing[1:]).value(), 2)
    assert_equal(len(trie.keys_with_prefix(backing[1:2])), 1)
    assert_true(trie.erase(backing[1:3]))
    assert_equal(len(trie), 0)
    with assert_raises():
        _ = trie.borrow_value(backing[1:3])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
