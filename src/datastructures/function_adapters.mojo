"""Owned adapters for nonraising, statically typed functions."""


@fieldwise_init
struct _Flow[
    A: Movable, B: Movable, C: Movable, F: def(var A) -> B, G: def(var B) -> C
](def(var A) -> C, Movable):
    var _first: Self.F
    var _second: Self.G

    @inline(.always)
    def __call__(self, var value: Self.A) -> Self.C:
        return self._second(self._first(value^))


@inline(.always)
def compose[
    A: Movable,
    B: Movable,
    C: Movable,
    //,
    G: def(var B) -> C,
    F: def(var A) -> B,
](var outer: G, var inner: F) -> _Flow[A, B, C, F, G]:
    """Own both stages and return a callable evaluating `outer(inner(value))`.
    """
    return {inner^, outer^}


@inline(.always)
def flow[
    A: Movable,
    B: Movable,
    C: Movable,
    //,
    F: def(var A) -> B,
    G: def(var B) -> C,
](var first: F, var second: G) -> _Flow[A, B, C, F, G]:
    """Own two stages in execution order and move each result to the next."""
    return {first^, second^}


@fieldwise_init
struct _Flip[A: Movable, B: Movable, C: Movable, F: def(var A, var B) -> C](
    def(var B, var A) -> C, Movable
):
    var _function: Self.F

    @inline(.always)
    def __call__(self, var right: Self.B, var left: Self.A) -> Self.C:
        return self._function(left^, right^)


@inline(.always)
def flip[
    A: Movable, B: Movable, C: Movable, //, F: def(var A, var B) -> C
](var function: F) -> _Flip[A, B, C, F]:
    """Accept the two owned arguments in reverse order."""
    return {function^}


@fieldwise_init
struct _Partial[
    A: Movable & Deinitable, B: Movable, C: Movable, F: def(A, var B) -> C
](def(var B) -> C, Movable):
    var _function: Self.F
    var _leading: Self.A

    @inline(.always)
    def __call__(self, var value: Self.B) -> Self.C:
        return self._function(self._leading, value^)


@inline(.always)
def partial[
    A: Movable & Deinitable, B: Movable, C: Movable, //, F: def(A, var B) -> C
](var function: F, var leading: A) -> _Partial[A, B, C, F]:
    """Bind the first argument by ownership and lend it on each invocation."""
    return {function^, leading^}
