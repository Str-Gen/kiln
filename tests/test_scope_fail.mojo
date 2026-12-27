from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import on_scope_exit, on_scope_success, on_scope_fail


enum LocalError(Equatable, ImplicitlyCopyable, Writable):
    case stop


def _fail(mut count: Int) raises LocalError:
    def rollback() {mut count}:
        count += 1

    with on_scope_fail(rollback):
        raise LocalError.stop


def test_preserve_typed_error() raises:
    var count = 0
    with assert_raises(error=LocalError.stop):
        _fail(count)
    assert_equal(count, 1)


def test_nested_inner_failure_outer_success() raises:
    var events = List[Int]()

    def record1() {mut events}:
        events.append(1)

    def record2() {mut events}:
        events.append(2)

    def record3() {mut events}:
        events.append(3)

    def record4() {mut events}:
        events.append(4)

    with on_scope_success(record4):
        with on_scope_fail(record3):
            try:
                with on_scope_exit(record2):
                    with on_scope_fail(record1):
                        raise Error("inner")
            except:
                pass
    var expected = [1, 2, 4]
    assert_equal(events, expected)


def test_disarm_and_rethrow() raises:
    var count = 0

    def add() {mut count}:
        count += 1

    with on_scope_fail(add):
        pass
    with assert_raises(contains="original"):
        with on_scope_fail(add) as control:
            control.disarm()
            raise Error("original")
    assert_equal(count, 0)
    with assert_raises(contains="again"):
        with on_scope_fail(add):
            try:
                raise Error("again")
            except e:
                raise e^
    assert_equal(count, 1)


def test_nested_propagation_and_regular_return() raises:
    var count = 0

    def add() {mut count}:
        count += 1

    def add_ten() {mut count}:
        count += 10

    var g = on_scope_fail(add)
    var moved = g^
    with assert_raises(error=LocalError.stop):
        with moved:
            with on_scope_fail(add_ten):
                raise LocalError.stop
    assert_equal(count, 11)
    _ = on_scope_fail(add)
    assert_equal(count, 11)


def _scenario(flags: Int, mut seq: Int) raises LocalError:
    def always() {mut seq}:
        seq = seq * 10 + 1

    def commit() {mut seq}:
        seq = seq * 10 + 2

    def undo() {mut seq}:
        seq = seq * 10 + 3

    with on_scope_exit(always) as a:
        with on_scope_success(commit) as b:
            with on_scope_fail(undo) as c:
                if flags & 1:
                    a.disarm()
                if flags & 2:
                    b.disarm()
                if flags & 4:
                    c.disarm()
                if flags & 8:
                    raise LocalError.stop
                if flags & 16:
                    return
            if flags & 32:
                raise LocalError.stop


def test_all_nested_paths() raises:
    for flags in range(64):
        var seq = 0
        var failed = False
        try:
            _scenario(flags, seq)
        except e:
            assert_equal(e, LocalError.stop)
            failed = True
        var inner = Bool(flags & 8)
        var outer = inner or (not Bool(flags & 16) and Bool(flags & 32))
        var expected = 0
        if inner and not Bool(flags & 4):
            expected = 3
        if not outer and not Bool(flags & 2):
            expected = 2
        if not Bool(flags & 1):
            expected = expected * 10 + 1
        assert_equal(failed, outer)
        assert_equal(seq, expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
