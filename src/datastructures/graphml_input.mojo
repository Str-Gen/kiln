"""Read the keys, topology and properties of one flat GraphML document."""
from std.math import isfinite
from .decimal import parse_decimal
from .graphml import GraphMLScope
from .graph import AdjacencyListGraph
from .integer_text import parse_integer
from .property_tree import PropertyTree
from .property_xml import XMLError
from .xml_reader import read_property_xml
from .xml_tokens import _skip


union GraphMLReadError(Equatable, ImplicitlyCopyable, Writable):
    """GraphML subset error. Declaration and record numbers are zero-based."""

    case envelope()
    case graph()
    case node(Int)
    case duplicate_node(Int)
    case edge(Int)
    case endpoint(Int)
    case direction(Int)
    case duplicate_edge(Int)
    case xml(XMLError)
    case unsupported()
    case lookup()
    case data(GraphMLScope, Int, Int)
    case key(Int)
    case duplicate_key(Int)
    case value()
    case index()


union GraphMLValue(Copyable, Equatable, Movable, Writable):
    """One owned typed value. Text copies take O(1+bytes), other copies O(1)."""

    case text(String)
    case boolean(Bool)
    case int32(Int32)
    case int64(Int64)
    case float32(Float32)
    case float64(Float64)


def _signed[d: DType](s: StringSpan) raises GraphMLReadError -> Scalar[d]:
    try:
        var (value, k) = parse_integer[d](s.as_bytes())
        if k == s.byte_length():
            return value
    except:
        pass
    raise GraphMLReadError.value()


enum GraphMLType(Equatable, ImplicitlyCopyable, Writable):
    """Supported scalar types for graph, node and edge properties."""

    case text
    case boolean
    case int32
    case int64
    case float32
    case float64

    def parse(self, text: StringSpan) raises GraphMLReadError -> GraphMLValue:
        """Consume a whole field, preserving text and rejecting empty numbers.

        Borrow for the call. Accept finite decimals and signed integers.
        Float32 narrows a Float64. See docs/read-graphml.md for grammar.
        O(1+bytes) time and storage.
        """
        if self == Self.text:
            return GraphMLValue.text(String(text))
        if self == Self.boolean:
            if text == "true" or text == "1":
                return GraphMLValue.boolean(True)
            if text == "false" or text == "0":
                return GraphMLValue.boolean(False)
            raise GraphMLReadError.value()
        var start = Int(text.startswith("+"))
        var s = text[byte=start:]
        if start and s.startswith("-"):
            raise GraphMLReadError.value()
        if self == Self.int32:
            return GraphMLValue.int32(_signed[DType.int32](s))
        if self == Self.int64:
            return GraphMLValue.int64(_signed[DType.int64](s))
        try:
            var (d, n) = parse_decimal(s.as_bytes())
            if n == s.byte_length():
                if self == Self.float64:
                    return GraphMLValue.float64(d)
                var x = Float32(d)
                if isfinite(x) and (d == 0 or x != 0):
                    return GraphMLValue.float32(x)
        except:
            pass
        raise GraphMLReadError.value()


@fieldwise_init
struct GraphMLDeclaration(Copyable, Movable):
    """A detached declaration. Absent scope applies to all supported records.

    Copies own their strings and cost O(1+stored bytes) time and space.
    """

    var id: String
    var name: String
    var scope: Optional[GraphMLScope]
    var dtype: GraphMLType
    var default_value: Optional[GraphMLValue]

    def accepts(self, scope: GraphMLScope) -> Bool:
        """Test the declared domain in O(1)."""
        return not self.scope or self.scope.value() == scope


def _root(tree: PropertyTree) raises GraphMLReadError -> Int:
    var root = tree._find(0, "graphml")
    if root < 0:
        raise GraphMLReadError.envelope()
    return root


def _attr(tree: PropertyTree, i: Int, name: StringSpan) -> Optional[String]:
    # Only the first child may contain attributes. Avoid a scan of all
    # descendants on records without attributes.
    ref children = tree._node(i).children
    if children and tree._node(children[0]).key == "<xmlattr>":
        ref at = tree._node(children[0]).children
        for j in at:
            if tree._node(j).key == name:
                return tree._node(j).value.copy()
    return None


def _required(
    tree: PropertyTree, i: Int, name: StringSpan
) raises GraphMLReadError -> String:
    var field = _attr(tree, i, name)
    if not field or not field.value():
        raise GraphMLReadError.value()
    return field.take()


def _space_only(s: StringSpan) -> Bool:
    return _skip(s.as_bytes(), 0) == s.byte_length()


def _ignore(tree: PropertyTree, i: Int) -> Bool:
    ref node = tree._node(i)
    return (
        node.key == "<xmlattr>"
        or node.key == "<xmlcomment>"
        or (node.key == "<xmltext>" and _space_only(node.value))
    )


def _leaf(tree: PropertyTree, i: Int) raises GraphMLReadError -> String:
    var out = String()
    for j in tree._node(i).children:
        ref child = tree._node(j)
        if child.key == "<xmltext>":
            out.write(child.value)
        elif not _ignore(tree, j):
            raise GraphMLReadError.value()
    return out^


def _type(s: StringSpan) raises GraphMLReadError -> GraphMLType:
    if s == "string":
        return GraphMLType.text
    if s == "boolean":
        return GraphMLType.boolean
    if s == "int":
        return GraphMLType.int32
    if s == "long":
        return GraphMLType.int64
    if s == "float":
        return GraphMLType.float32
    if s == "double":
        return GraphMLType.float64
    raise GraphMLReadError.value()


def _key(
    tree: PropertyTree, i: Int
) raises GraphMLReadError -> GraphMLDeclaration:
    var id = _required(tree, i, "id")
    var name = _required(tree, i, "attr.name")
    var dtype = _type(_required(tree, i, "attr.type"))
    var domain = _attr(tree, i, "for")
    var scope: Optional[GraphMLScope] = None
    if domain and domain.value() != "all":
        if domain.value() == "graph":
            scope = GraphMLScope.graph
        elif domain.value() == "node":
            scope = GraphMLScope.node
        elif domain.value() == "edge":
            scope = GraphMLScope.edge
        else:
            raise GraphMLReadError.value()
    var fallback: Optional[GraphMLValue] = None
    for j in tree._node(i).children:
        if _ignore(tree, j):
            continue
        if fallback or tree._node(j).key != "default":
            raise GraphMLReadError.value()
        fallback = dtype.parse(_leaf(tree, j))
    return {id^, name^, scope, dtype, fallback^}


struct GraphMLKeys(Copyable, Movable, Sized):
    """An ordered, owned key index. Deep copies preserve declaration order."""

    var _items: List[GraphMLDeclaration]
    var _index: Dict[String, Int]

    def __init__(out self, tree: PropertyTree) raises GraphMLReadError:
        """Index all key elements of a read_property_xml result.

        No graph required. Missing keys give an empty index. Require
        unique IDs, valid names, domains, types and optional defaults.
        Expected O(1+bytes) time and space, quadratic time on collisions.
        """
        var items = List[GraphMLDeclaration]()
        var index = Dict[String, Int]()
        for i in tree._node(_root(tree)).children:
            if tree._node(i).key != "key":
                continue
            var k = len(items)
            var key: GraphMLDeclaration
            try:
                key = _key(tree, i)
            except:
                raise GraphMLReadError.key(k)
            if key.id in index:
                raise GraphMLReadError.duplicate_key(k)
            index[key.id.copy()] = k
            items.append(key^)
        self._items = items^
        self._index = index^

    def __len__(self) -> Int:
        """Count declarations in O(1)."""
        return len(self._items)

    def index(self, id: StringSpan) -> Optional[Int]:
        """Resolve an exact id or return None. Expected O(1+id bytes)."""
        return self._index.get(String(id))

    def __getitem__(
        self, i: Int
    ) raises GraphMLReadError -> ref[self._items[0]] GraphMLDeclaration:
        """Borrow declaration i until this snapshot moves or dies. O(1)."""
        if i < 0 or i >= len(self):
            raise GraphMLReadError.index()
        return self._items[i]


def _graph(tree: PropertyTree) raises GraphMLReadError -> Int:
    var root = _root(tree)
    var graph = tree._find(root, "graph")
    if graph < 0 or tree._find(root, "graph", 1) >= 0:
        raise GraphMLReadError.graph()
    return graph


struct GraphMLNodes(Copyable, Movable, Sized):
    """Owned, inverse vertex-name tables. A deep copy has independent storage.
    """

    var _names: List[String]
    var _index: Dict[String, Int]

    def __init__(out self, tree: PropertyTree) raises GraphMLReadError:
        """Index direct nodes of the single graph of a read_property_xml result.

        Assign zero-based vertices in declaration order. Ignore edges and
        data. Allow no nodes. Reject empty, missing and duplicate IDs.
        Expected O(1+bytes) time and space, quadratic time on collisions.
        """
        var names = List[String]()
        var index = Dict[String, Int]()
        for i in tree._node(_graph(tree)).children:
            if tree._node(i).key != "node":
                continue
            var k = len(names)
            var name: String
            try:
                name = _required(tree, i, "id")
            except:
                raise GraphMLReadError.node(k)
            if name in index:
                raise GraphMLReadError.duplicate_node(k)
            index[name.copy()] = k
            names.append(name^)
        self._names = names^
        self._index = index^

    def __len__(self) -> Int:
        """Count declared nodes in O(1)."""
        return len(self._names)

    def index(self, id: StringSpan) -> Optional[Int]:
        """Resolve an exact ID or return None. Expected O(1+ID bytes)."""
        return self._index.get(String(id))

    def __getitem__(
        self, vertex: Int
    ) raises GraphMLReadError -> ref[self._names[0]] String:
        """Borrow an ID until owner move or destruction. O(1), reject invalid indices.
        """
        if vertex < 0 or vertex >= len(self):
            raise GraphMLReadError.index()
        return self._names[vertex]


@fieldwise_init
struct GraphMLLink(Copyable, Movable):
    """Dense endpoints in input order. Copies own the optional ID in O(1+bytes).
    """

    var source: Int
    var target: Int
    var id: Optional[String]


def _endpoint(
    tree: PropertyTree, i: Int, k: Int, nodes: GraphMLNodes, name: StringSpan
) raises GraphMLReadError -> Int:
    var id = _attr(tree, i, name)
    if not id or not id.value():
        raise GraphMLReadError.edge(k)
    var vertex = nodes._index.get(id.value(), -1)
    if vertex < 0:
        raise GraphMLReadError.endpoint(k)
    return vertex


struct GraphMLTopology(Copyable, Movable, Sized):
    """An owned flat graph snapshot. Deep copies preserve both input orders."""

    var _nodes: GraphMLNodes
    var _directed: Bool
    var _links: List[GraphMLLink]
    var _index: Dict[String, Int]

    def __init__(out self, tree: PropertyTree) raises GraphMLReadError:
        """Resolve edges of the single graph of a read_property_xml result.

        Accept no edges, loops and repeated endpoints. Check all names
        against the complete node index. Require uniform direction and
        unique supplied edge IDs. Expected O(1+bytes) time and space,
        quadratic time on collisions. See docs/read-graphml.md.
        """
        var nodes = GraphMLNodes(tree)
        var g = _graph(tree)
        var orientation = _attr(tree, g, "edgedefault")
        if not orientation or (
            orientation.value() != "directed"
            and orientation.value() != "undirected"
        ):
            raise GraphMLReadError.graph()
        var directed = orientation.value() == "directed"
        var links = List[GraphMLLink]()
        var index = Dict[String, Int]()
        for i in tree._node(g).children:
            if tree._node(i).key != "edge":
                continue
            var k = len(links)
            var a = _endpoint(tree, i, k, nodes, "source")
            var b = _endpoint(tree, i, k, nodes, "target")
            var flag = _attr(tree, i, "directed")
            if flag:
                var agrees = flag.value() == "1" or flag.value() == "true"
                if not directed:
                    agrees = flag.value() == "0" or flag.value() == "false"
                if not agrees:
                    raise GraphMLReadError.direction(k)
            var id = _attr(tree, i, "id")
            if id:
                if not id.value():
                    raise GraphMLReadError.edge(k)
                if id.value() in index:
                    raise GraphMLReadError.duplicate_edge(k)
                index[id.value().copy()] = k
            links.append(GraphMLLink(a, b, id^))
        self._nodes = nodes^
        self._directed = directed
        self._links = links^
        self._index = index^

    def __len__(self) -> Int:
        """Count input edges, including each undirected edge once, in O(1)."""
        return len(self._links)

    def directed(self) -> Bool:
        """Return the common orientation in O(1), even for an empty graph."""
        return self._directed

    def nodes(self) -> ref[self._nodes] GraphMLNodes:
        """Borrow the node index until owner move or destruction. O(1)."""
        return self._nodes

    def edge_index(self, id: StringSpan) -> Optional[Int]:
        """Resolve a named edge or return None. Expected O(1+ID bytes)."""
        return self._index.get(String(id))

    def __getitem__(
        self, i: Int
    ) raises GraphMLReadError -> ref[self._links[0]] GraphMLLink:
        """Borrow edge i until owner move or destruction. O(1). Check bounds."""
        if i < 0 or i >= len(self):
            raise GraphMLReadError.index()
        return self._links[i]

    def adjacency(self) raises -> AdjacencyListGraph:
        """Build independent rows in O(1+V+E) time and space, preserving order.

        Add the reverse of every undirected non-loop. Require representable
        vertex and arc counts. Include empty rows for isolates.
        """
        var result = AdjacencyListGraph(len(self._nodes))
        for link in self._links:
            result.add_edge(link.source, link.target)
            if not self._directed and link.source != link.target:
                result.add_edge(link.target, link.source)
        return result^


comptime _Properties = Dict[Tuple[Int, Int], GraphMLValue]


def _record(scope: GraphMLScope, i: Int, vertices: Int) -> Int:
    # Each record corresponds to at least one node of the same XML tree.
    if scope == GraphMLScope.graph:
        return -1
    return i if scope == GraphMLScope.node else vertices + i


def _fields(
    tree: PropertyTree,
    at: Int,
    keys: GraphMLKeys,
    scope: GraphMLScope,
    i: Int,
    vertices: Int,
    mut table: _Properties,
) raises GraphMLReadError:
    var r = _record(scope, i, vertices)
    var field = 0
    for j in tree._node(at).children:
        if _ignore(tree, j):
            continue
        ref name = tree._node(j).key
        if scope == GraphMLScope.graph and (name == "node" or name == "edge"):
            continue
        if name != "data":
            raise GraphMLReadError.unsupported()
        try:
            var id = _required(tree, j, "key")
            var key = keys._index.get(id, -1)
            if (
                key < 0
                or not keys._items[key].accepts(scope)
                or (r, key) in table
            ):
                raise GraphMLReadError.value()
            var value = keys._items[key].dtype.parse(_leaf(tree, j))
            table[(r, key)] = value^
        except:
            raise GraphMLReadError.data(scope, i, field)
        field += 1


struct GraphMLDocument(Copyable, Movable):
    """An owned graph, declaration index and sparse explicit properties.

    Read with read_graphml. A deep copy costs expected linear time and
    space in the stored records and bytes. See docs/read-graphml.md.
    """

    var _keys: GraphMLKeys
    var _topology: GraphMLTopology
    var _id: Optional[String]
    var _values: _Properties

    def __init__(out self, *, _tree: PropertyTree) raises GraphMLReadError:
        var keys = GraphMLKeys(_tree)
        var topology = GraphMLTopology(_tree)
        var g = _graph(_tree)
        for i in _tree._node(_root(_tree)).children:
            if i != g and _tree._node(i).key != "key" and not _ignore(_tree, i):
                raise GraphMLReadError.unsupported()
        var id = _attr(_tree, g, "id")
        if id and not id.value():
            raise GraphMLReadError.graph()
        var table = _Properties()
        var n = len(topology.nodes())
        _fields(_tree, g, keys, GraphMLScope.graph, 0, n, table)
        var v = 0
        var e = 0
        for i in _tree._node(g).children:
            ref name = _tree._node(i).key
            if name == "node":
                _fields(_tree, i, keys, GraphMLScope.node, v, n, table)
                v += 1
            elif name == "edge":
                _fields(_tree, i, keys, GraphMLScope.edge, e, n, table)
                e += 1
        self._keys = keys^
        self._topology = topology^
        self._id = id^
        self._values = table^

    def keys(self) -> ref[self._keys] GraphMLKeys:
        """Borrow all declarations until move or destruction. O(1)."""
        return self._keys

    def topology(self) -> ref[self._topology] GraphMLTopology:
        """Borrow the ordered graph until move or destruction. O(1)."""
        return self._topology

    def graph_id(self) -> Optional[String]:
        """Copy the optional graph ID in O(1+ID bytes) time and storage."""
        return self._id.copy()

    def property_count(self) -> Int:
        """Count explicit values in O(1), excluding all defaults."""
        return len(self._values)

    def value(
        self,
        scope: GraphMLScope,
        record: Int,
        id: StringSpan,
        *,
        use_default: Bool = True,
    ) raises GraphMLReadError -> Optional[GraphMLValue]:
        """Copy a property, declared default or None. Graph record is zero.

        Check record, key and scope first. Expected O(1+ID and result
        bytes) time and space. Collisions can scan all keys and fields.
        """
        var n = len(self._topology.nodes())
        var count = 1
        if scope == GraphMLScope.node:
            count = n
        elif scope == GraphMLScope.edge:
            count = len(self._topology)
        if record < 0 or record >= count:
            raise GraphMLReadError.index()
        var k = self._keys._index.get(String(id), -1)
        if k < 0 or not self._keys._items[k].accepts(scope):
            raise GraphMLReadError.lookup()
        var v = self._values.get((_record(scope, record, n), k))
        if v or not use_default:
            return v^
        return self._keys._items[k].default_value.copy()


def read_graphml[
    width: Int = 1
](
    source: StringSpan,
    *,
    max_bytes: Int = 1048576,
    max_nodes: Int = 65536,
    max_depth: Int = 256,
) raises GraphMLReadError -> GraphMLDocument:
    """Read one flat graph from borrowed UTF-8. Return an independent snapshot.

    Require a graphml envelope and exactly one graph, possibly empty.
    Reject empty input. XML limits match read_property_xml. Expected
    O(1+bytes) time and space, quadratic time under hash collisions.
    No outside resources are read. See docs/read-graphml.md.
    """
    var tree: PropertyTree
    try:
        tree = read_property_xml[width](
            source,
            max_bytes=max_bytes,
            max_nodes=max_nodes,
            max_depth=max_depth,
        )
    except err:
        raise GraphMLReadError.xml(err)
    return GraphMLDocument(_tree=tree)
