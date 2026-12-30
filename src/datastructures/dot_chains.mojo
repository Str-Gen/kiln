"""Intern DOT names in order and expand edge chains. See docs/read-graphviz.md."""

from std.collections import ImmSpan
from .dot_defaults import DOTDefaults, DOTScope, _Attrs
from .dot_ports import DOTEndpoint, DOTPort
from .dot_tokens import DOTError
from .graph import AdjacencyListGraph


@fieldwise_init
struct DOTNode(Copyable, Movable):
    """Owned name and effective attributes at the current statement."""

    var name: String
    var attributes: _Attrs


struct DOTEdge(Copyable, Movable):
    """First encounter orientation, dense endpoints and owned attributes."""

    var source: Int
    var target: Int
    var attributes: _Attrs
    var source_port: Optional[DOTPort]
    var target_port: Optional[DOTPort]

    def __init__(
        out self,
        source: Int,
        target: Int,
        var attributes: _Attrs,
        *,
        var source_port: Optional[DOTPort] = None,
        var target_port: Optional[DOTPort] = None,
    ):
        """Own both endpoint annotations and the attribute map by transfer."""
        self.source = source
        self.target = target
        self.attributes = attributes^
        self.source_port = source_port^
        self.target_port = target_port^


struct DOTTopology(Copyable, Movable):
    """Own nodes in discovery order and logical edges in first encounter order.

    End record borrows before mutation, move or drop. Copies are deep.
    Assume representable sizes and ordinary hashing. Costs of edits
    exclude copying text and attributes. See docs/read-graphviz.md.
    """

    var _directed: Bool
    var _strict: Bool
    var _ids: Dict[String, Int]
    var _nodes: List[DOTNode]
    var _edges: List[DOTEdge]
    var _pairs: Dict[Tuple[Int, Int], Int]

    def __init__(out self, directed: Bool, *, strict: Bool = False):
        """Start empty in O(1). Only strict graphs coalesce repeated pairs."""
        self._directed = directed
        self._strict = strict
        self._ids = Dict[String, Int]()
        self._nodes = List[DOTNode]()
        self._edges = List[DOTEdge]()
        self._pairs = Dict[Tuple[Int, Int], Int]()

    def directed(self) -> Bool:
        """Return the orientation in O(1), even when empty."""
        return self._directed

    def strict(self) -> Bool:
        """Return the duplicate policy in O(1), even when empty."""
        return self._strict

    def node_count(self) -> Int:
        """Count distinct node names in O(1)."""
        return len(self._nodes)

    def edge_count(self) -> Int:
        """Count logical edges including loops in O(1)."""
        return len(self._edges)

    def index(self, name: StringSpan) -> Optional[Int]:
        """Resolve an exact name in expected O(1+bytes), returning None on a miss.
        """
        return self._ids.get(String(name))

    def node(self, i: Int) raises DOTError -> ref[self._nodes[0]] DOTNode:
        """Borrow node i in O(1). Reject indices outside [0,node_count)."""
        if i < 0 or i >= len(self._nodes):
            raise DOTError.index(i)
        return self._nodes[i]

    def edge(self, i: Int) raises DOTError -> ref[self._edges[0]] DOTEdge:
        """Borrow edge i in O(1). Reject indices outside [0,edge_count)."""
        if i < 0 or i >= len(self._edges):
            raise DOTError.index(i)
        return self._edges[i]

    def _intern(mut self, name: String, defaults: DOTDefaults) -> Int:
        var id = self._ids.get(name, -1)
        if id < 0:
            id = len(self._nodes)
            self._ids[name.copy()] = id
            self._nodes.append(
                DOTNode(name.copy(), defaults.attributes(DOTScope.node))
            )
        return id

    def add_node(
        mut self,
        name: StringSpan,
        defaults: DOTDefaults = DOTDefaults(),
        attrs: _Attrs = _Attrs(),
    ) -> Int:
        """Insert or update a name including empty text and return its ID.

        Borrow all inputs. Copy defaults only on creation, then apply
        explicit attributes. Expected amortized O(1+name bytes) plus maps.
        """
        var id = self._intern(String(name), defaults)
        self._nodes[id].attributes.update(attrs)
        return id

    def _link(
        mut self,
        u: Int,
        v: Int,
        defaults: DOTDefaults,
        attrs: _Attrs,
        source: Optional[DOTPort] = None,
        target: Optional[DOTPort] = None,
    ):
        if self._strict:
            var key = (v, u) if not self._directed and u > v else (u, v)
            var found = self._pairs.get(key, -1)
            if found >= 0:
                ref edge = self._edges[found]
                edge.attributes.update(attrs)
                # A strict undirected repeat can reverse the stored link.
                # Omitted fields leave the existing annotations untouched.
                if edge.source == u:
                    if source:
                        edge.source_port = source.copy()
                    if target:
                        edge.target_port = target.copy()
                else:
                    if source:
                        edge.target_port = source.copy()
                    if target:
                        edge.source_port = target.copy()
                return
            self._pairs[key] = len(self._edges)
        var effective = defaults.attributes(DOTScope.edge)
        effective.update(attrs)
        self._edges.append(
            DOTEdge(
                u,
                v,
                effective^,
                source_port=source.copy(),
                target_port=target.copy(),
            )
        )

    def add_chain(
        mut self,
        names: ImmSpan[String, _],
        defaults: DOTDefaults = DOTDefaults(),
        attrs: _Attrs = _Attrs(),
    ) raises DOTError -> Int:
        """Add consecutive edges and return the count of new logical edges.

        Borrow inputs. Reject fewer than two names before any change.
        Expected amortized linear work in names and bytes plus maps.
        """
        if len(names) < 2:
            raise DOTError.short_chain()
        var before = len(self._edges)
        var u = self._intern(names[0], defaults)
        for i in range(1, len(names)):
            var v = self._intern(names[i], defaults)
            self._link(u, v, defaults, attrs)
            u = v
        return len(self._edges) - before

    def add_endpoints(
        mut self,
        endpoints: ImmSpan[DOTEndpoint, _],
        defaults: DOTDefaults = DOTDefaults(),
        attrs: _Attrs = _Attrs(),
    ) raises DOTError -> Int:
        """Expand a borrowed chain. Return the number of new logical edges.

        Reject fewer than two endpoints before mutation. Intern by name,
        retaining explicit ports per edge in first-encounter orientation.
        Expected amortized linear work in endpoints and bytes plus maps.
        As with add_chain, end all record borrows before mutation.
        """
        if len(endpoints) < 2:
            raise DOTError.short_chain()
        var before = len(self._edges)
        var u = self._intern(endpoints[0].name, defaults)
        for i in range(1, len(endpoints)):
            var v = self._intern(endpoints[i].name, defaults)
            self._link(
                u, v, defaults, attrs, endpoints[i - 1].port, endpoints[i].port
            )
            u = v
        return len(self._edges) - before

    def adjacency(self) raises -> AdjacencyListGraph:
        """Build independent rows in O(1+V+E) time and space.

        Reverse undirected non-loops too. Preserve isolates and empty
        graphs. AdjacencyListGraph rejects unrepresentable counts.
        """
        var result = AdjacencyListGraph(len(self._nodes))
        for e in self._edges:
            result.add_edge(e.source, e.target)
            if not self._directed and e.source != e.target:
                result.add_edge(e.target, e.source)
        return result^
