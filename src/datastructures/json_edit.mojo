"""Transactional edits of preorder JSON trees. See docs/json-edits.md."""
from .json_pointer import JSONPointerError, json_pointer
from .json_tree import JSONDocument, JSONKind, _DocumentStorage, _Node, _Branch


def _past(doc: JSONDocument, var i: Int) -> Int:
    # Last descendant ends the subtree's contiguous preorder interval.
    while doc._nodes[i].branch >= 0:
        ref children = doc._branches[doc._nodes[i].branch].children
        if not len(children):
            break
        i = children[len(children) - 1]
    return i + 1


@fieldwise_init
struct _Parent(ImplicitlyCopyable):
    var branch: Int
    var remaining: Int


struct _Builder(Movable):
    var data: _DocumentStorage
    var parents: List[_Parent]

    def __init__(out self, n: Int):
        self.data = _DocumentStorage(
            List[_Node](capacity=n), List[_Branch](), List[Dict[String, Int]]()
        )
        self.parents = List[_Parent]()

    def append(mut self, node: _Node, name: String, count: Int):
        var index = len(self.data.nodes)
        if self.parents:
            ref parent = self.parents[len(self.parents) - 1]
            ref branch = self.data.branches[parent.branch]
            branch.children.append(index)
            if branch.table >= 0:
                ref table = self.data.tables[branch.table]
                var target = -1 if name in table else index
                table[name.copy()] = target
            parent.remaining -= 1
            if not parent.remaining:
                _ = self.parents.pop()
        var b = -1
        if node.branch >= 0:
            b = len(self.data.branches)
            var slot = -1
            if node.kind == JSONKind.object:
                slot = len(self.data.tables)
                self.data.tables.append(Dict[String, Int]())
            self.data.branches.append(_Branch(List[Int](capacity=count), slot))
            if count:
                self.parents.append(_Parent(b, count))
        self.data.nodes.append(
            _Node(node.kind, name.copy(), node.text.copy(), b)
        )

    def copy_range(mut self, doc: JSONDocument, first: Int, past: Int):
        for i in range(first, past):
            ref node = doc._nodes[i]
            var count = 0
            if node.branch >= 0:
                count = len(doc._branches[node.branch].children)
            self.append(node, node.name, count)

    def graft(mut self, value: JSONDocument, name: String):
        ref root = value._nodes[0]
        var count = 0
        if root.branch >= 0:
            count = len(value._branches[root.branch].children)
        self.append(root, name, count)
        self.copy_range(value, 1, len(value))

    def finish(deinit self) -> JSONDocument:
        debug_assert(not self.parents)
        return JSONDocument(self.data^)


def json_replace(
    doc: JSONDocument, path: StringSpan, value: JSONDocument
) raises JSONPointerError -> JSONDocument:
    """Replace one existing target. Empty path copies the supplied root.

    Follow json_pointer errors. Borrow inputs, preserve both and return a
    separate snapshot. For path length p, removed depth d, output size s
    and largest object m, O(p+d+s+1) expected, O(d+(m+1)(p+s+1)) worst
    time. O(p+s+1) total space.
    """
    var i = json_pointer(doc, path)
    if i == 0:
        return value.copy()
    var end = _past(doc, i)
    var builder = _Builder(len(doc) - (end - i) + len(value))
    builder.copy_range(doc, 0, i)
    builder.graft(value, doc._nodes[i].name)
    builder.copy_range(doc, end, len(doc))
    return builder^.finish()
