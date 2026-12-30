"""Read one complete graph from the Kiln subset of Graphviz DOT."""

from std.collections import Set
from .dot_chains import DOTTopology
from .dot_defaults import DOTDefaults, DOTScope, _Attrs, _DOTInput
from .dot_ports import DOTEndpoint, _endpoint
from .dot_tokens import DOTError, DOTTokenKind


comptime _K = DOTTokenKind


@fieldwise_init
struct DOTDocument(Copyable, Movable):
    """Owned optional name, root graph attributes and flattened topology.

    Copies are deep. See docs/read-graphviz.md for supported statements.
    """

    var name: Optional[String]
    var attributes: _Attrs
    var topology: DOTTopology


def _statement[
    width: Int, o: ImmOrigin
](
    mut stream: _DOTInput[width, o],
    mut graph: DOTTopology,
    mut defaults: DOTDefaults,
    ports: Bool,
) raises DOTError:
    var kind = stream.current.kind
    if kind == _K.graph or kind == _K.node or kind == _K.edge:
        _ = stream.take()
        var scope = DOTScope.graph
        if kind == _K.node:
            scope = DOTScope.node
        elif kind == _K.edge:
            scope = DOTScope.edge
        if stream.current.kind != _K.left_bracket:
            raise DOTError.syntax(stream.current.start)
        defaults.apply(scope, stream.attrs())
        return
    var first = stream.name()
    if stream.current.kind == _K.equal:
        _ = stream.take()
        var value = stream.name()
        defaults.set(DOTScope.graph, first, value)
        return
    var op = _K.arrow if graph.directed() else _K.dash
    if ports:
        var start = _endpoint(stream, first^)
        if stream.current.kind != _K.arrow and stream.current.kind != _K.dash:
            _ = graph.add_node(start.name, defaults, stream.attrs())
            return
        var endpoints = List[DOTEndpoint]()
        endpoints.append(start^)
        while stream.current.kind == _K.arrow or stream.current.kind == _K.dash:
            stream.expect(op)
            var name = stream.name()
            endpoints.append(_endpoint(stream, name^))
        _ = graph.add_endpoints(endpoints, defaults, stream.attrs())
        return
    if stream.current.kind != _K.arrow and stream.current.kind != _K.dash:
        _ = graph.add_node(first, defaults, stream.attrs())
        return
    var names = List[String]()
    names.append(first^)
    while stream.current.kind == _K.arrow or stream.current.kind == _K.dash:
        stream.expect(op)
        names.append(stream.name())
    _ = graph.add_chain(names, defaults, stream.attrs())


def read_graphviz[
    o: ImmOrigin, //, width: Int = 1
](text: StringSpan[o], *, ports: Bool = False) raises DOTError -> DOTDocument:
    """Parse one DOT document and own all results. Use DOTLexer widths.

    Set ports=True to retain optional edge port suffixes.
    Require a complete graph or digraph. Reject blank input and trailing
    tokens. Nested blocks scope defaults and share node identity.
    Expected linear work in input plus map operations and expanded
    attributes. See docs/read-graphviz.md for costs and grammar.
    """
    var stream = _DOTInput[width, o](text)
    var strict = stream.current.kind == _K.strict
    if strict:
        _ = stream.take()
    var directed = stream.current.kind == _K.digraph
    stream.expect(_K.digraph if directed else _K.graph)
    var name = Optional[String]()
    if stream.current.kind == _K.identifier:
        name = stream.name()
    stream.expect(_K.left_brace)
    var graph = DOTTopology(directed, strict=strict)
    var defaults = DOTDefaults()
    var seen = Set[String]()
    # Each non-root block has exactly one mark, including empty blocks.
    while True:
        var kind = stream.current.kind
        if kind == _K.right_brace:
            _ = stream.take()
            if defaults.depth() == 0:
                break
            defaults.leave()
        elif kind == _K.left_brace or kind == _K.subgraph:
            if kind == _K.subgraph:
                _ = stream.take()
                if stream.current.kind == _K.identifier:
                    var start = stream.current.start
                    var id = stream.name()
                    if id in seen:
                        raise DOTError.syntax(start)
                    seen.add(id^)
            stream.expect(_K.left_brace)
            defaults.enter()
        elif kind == _K.semicolon:
            _ = stream.take()
        else:
            _statement(stream, graph, defaults, ports)
    stream.expect(_K.end)
    return {name^, defaults.attributes(DOTScope.graph), graph^}
