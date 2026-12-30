"""Replay atomic plans on independent ordered lists and explicit objects."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JSONEdit,
    JSONBatchError,
    JSONPointerError,
    JSONTransferError,
    json_apply,
)
from json_edit_model import document, check, render


def test_ordered_replay() raises:
    var doc = document("[0,1,2]")
    var items: List[Int] = [0, 1, 2]
    var edits = List[JSONEdit]()
    var seed = UInt64(20261230)
    for i in range(120):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var n = len(items)
        var a = Int(seed >> 40) % n
        var b = Int((seed >> 16) & 65535) % n
        var src = String("/") + String(a)
        var path = String("/") + String(b)
        if i % 5 == 0:
            edits.append(JSONEdit.add("/-", document(String(i))))
            items.append(i)
        elif i % 5 == 1:
            edits.append(JSONEdit.copy_from(src^, path^))
            var value = items[a]
            items.insert(b, value)
        elif i % 5 == 2:
            edits.append(JSONEdit.move_from(src^, path^))
            var value = items.pop(a)
            items.insert(b, value)
        elif i % 5 == 3:
            edits.append(JSONEdit.replace(path^, document(String(-i))))
            items[b] = -i
        else:
            edits.append(JSONEdit.remove(path^))
            _ = items.pop(b)
        if i % 5 == 4:
            var fields = List[String]()
            for value in items:
                fields.append(String(value))
            check(
                json_apply(doc, edits),
                String("[") + StringSpan(",").join(fields) + "]",
            )
            assert_equal(render(doc), "[0,1,2]")


def test_plan_ownership_and_root() raises:
    var commands = List[JSONEdit]()
    var doc = document("null")
    check(json_apply(doc, commands), "null")
    commands.append(JSONEdit.add("", document('{"a/b":[1,2],"x":false}')))
    commands.append(JSONEdit.replace("/x", document('{"k":true}')))
    commands.append(JSONEdit.copy_from("/a~1b", "/x/~0"))
    commands.append(JSONEdit.move_from("/a~1b/0", "/x/~0/-"))
    commands.append(JSONEdit.remove("/a~1b"))
    commands.append(JSONEdit.move_from("/x", ""))
    var plan = commands.copy()
    commands.clear()
    for _ in range(3):
        check(json_apply(doc, plan), '{"k":true,"~":[1,2,1]}')
    assert_equal(render(doc), "null")


def test_failure_at_every_step() raises:
    var doc = document('{"a":[]}')
    for fail in range(17):
        var commands = List[JSONEdit]()
        commands.append(JSONEdit.remove("/ignore"))
        for i in range(17):
            if i == fail:
                commands.append(JSONEdit.replace("/missing", document("0")))
            else:
                commands.append(JSONEdit.add("/a/-", document(String(i))))
        commands.append(JSONEdit.remove("bad"))
        var err = JSONBatchError(
            fail, JSONTransferError.target(JSONPointerError.missing_key(1))
        )
        with assert_raises(error=err):
            _ = json_apply(doc, Span(commands)[1:])
        assert_equal(render(doc), '{"a":[]}')
        var prefix = json_apply(doc, Span(commands)[1 : 1 + fail])
        assert_equal(prefix.child_count(prefix.member(0, "a")), fail)


def test_diagnostics() raises:
    var doc = document('{"a":[1]}')
    var commands = List[JSONEdit]()
    commands.append(JSONEdit.remove("/a/0"))
    commands.append(JSONEdit.copy_from("/a/0", "/x"))
    var src = JSONTransferError.source(JSONPointerError.index_out_of_range(3))
    with assert_raises(error=JSONBatchError(1, src)):
        _ = json_apply(doc, commands)
    commands[1] = JSONEdit.move_from("/a", "/a/-")
    with assert_raises(error=JSONBatchError(1, JSONTransferError.descendant())):
        _ = json_apply(doc, commands)
    commands[1] = JSONEdit.remove("")
    var target = JSONTransferError.target(JSONPointerError.no_parent())
    with assert_raises(error=JSONBatchError(1, target)):
        _ = json_apply(doc, commands)
    commands[1] = JSONEdit.add("/a/2", document("7"))
    var invalid = JSONTransferError.target(
        JSONPointerError.index_out_of_range(3)
    )
    with assert_raises(error=JSONBatchError(1, invalid)):
        _ = json_apply(doc, commands)
    check(doc, '{"a":[1]}')


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
