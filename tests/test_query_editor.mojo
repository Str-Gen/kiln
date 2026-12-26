from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import QueryEditor, QueryPairs, percent_decode, URLError


def test_edits() raises:
    var q = QueryEditor("x&x=&b&&k=%3d".as_bytes())
    assert_equal(len(q), 5)
    assert_true(not q.value(0))
    assert_true(q.value(1))
    assert_equal(len(q.value(1).value()), 0)
    q.append("x".as_bytes(), "a +&=/%?#".as_bytes())
    q.replace(2, "&=".as_bytes())
    q.erase(3)
    assert_equal(q.encoded(), "x&x=&%26%3D&k=%3d&x=a%20+%26=/%25?%23")
    var other = q.copy()
    other.replace_encoded(0, "b%41=%7e".as_bytes())
    other.append_encoded("n=v%2f".as_bytes())
    assert_equal(
        other.encoded(), "b%41=%7e&x=&%26%3D&k=%3d&x=a%20+%26=/%25?%23&n=v%2f"
    )
    assert_equal(len(q), 5)
    var name: List[UInt8] = [98, 65]
    assert_equal(other.key(0), name)
    var tilde: List[UInt8] = [126]
    assert_equal(other.value(0).value(), tilde)
    assert_true(not q.value(0))


def test_arbitrary_bytes_and_model() raises:
    var q = QueryEditor()
    var bytes = List[UInt8]()
    for i in range(256):
        bytes.append(UInt8(i))
        q.append(bytes, bytes)
        if i % 7 == 0:
            q.append("flag".as_bytes())
    var s = q.encoded()
    var index = 0
    var number = 0
    for entry in QueryPairs(s.as_bytes()):
        assert_equal(percent_decode(entry.key), q.key(index))
        assert_equal(entry.has_value, Bool(q.value(index)))
        if entry.has_value:
            number += 1
            var data = percent_decode(entry.value)
            assert_equal(data, q.value(index).value())
            assert_equal(len(data), number)
            for i in range(number):
                assert_equal(data[i], UInt8(i))
        else:
            var flag: List[UInt8] = [102, 108, 97, 103]
            assert_equal(q.key(index), flag)
        index += 1
    assert_equal(index, len(q))
    assert_equal(number, 256)
    while len(q):
        q.erase(len(q) // 2)
    assert_equal(q.encoded(), "")


def test_failure_atomicity() raises:
    var q = QueryEditor()
    with assert_raises():
        q.append("".as_bytes())
    q.append("".as_bytes(), "".as_bytes())
    assert_equal(q.encoded(), "=")
    q.append("".as_bytes())
    with assert_raises():
        q.erase(0)
    for i in [-1, 2, 7]:
        with assert_raises():
            q.erase(i)
        with assert_raises():
            _ = q.value(i)
        with assert_raises():
            q.replace(i, "ok".as_bytes())
    for bad in ["?x&x", "a%%", "a b", "k=#", "k=%xy"]:
        with assert_raises():
            q.replace_encoded(0, bad.as_bytes())
        with assert_raises():
            q.append_encoded(bad.as_bytes())
    assert_equal(q.encoded(), "=&")
    var failed = False
    try:
        q.replace_encoded(-1, "%xx".as_bytes())
    except e:
        assert_equal(e, URLError.invalid_index(-1))
        failed = True
    assert_true(failed)
    with assert_raises():
        _ = QueryEditor("x%".as_bytes())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
