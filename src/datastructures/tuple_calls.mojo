"""Call ordinary functions with heterogeneous argument lists."""

from std.builtin.rebind import downcast


@inline(.always)
def _call[
    R: Movable, *Args: Movable & Deinitable, F: def(*values: *Args) raises -> R
](f: F, *values: *Args) raises -> R:
    return f(*values)


struct _Unpack[
    R: Movable, *Ts: Movable & Deinitable, F: def(*values: *Ts) raises -> R
]:
    @staticmethod
    @inline(.always)
    def feed[
        *Args: Movable & Deinitable
    ](f: Self.F, fields: Tuple[*Self.Ts], *prefix: *Args) raises -> Self.R:
        # Keep each pack borrowed. At depth i the pack is fields[0:i].
        comptime if Args.length == Self.Ts.length:
            # The compiler treats the two packs as distinct even at full
            # length. Prove element equality before refining the signature.
            comptime for i in range(Args.length):
                comptime assert Args[i] == Self.Ts[i]
            comptime Target = downcast[
                Self.F, def(*values: *Args) raises -> Self.R
            ]
            return _call(rebind[Target](f), *prefix)
        else:
            return Self.feed(f, fields, *prefix, fields[Args.length])


def unpack[
    R: Movable, *Ts: Movable & Deinitable, F: def(*values: *Ts) raises -> R
](f: F, fields: Tuple[*Ts]) raises -> R:
    """Invoke f once with every field borrowed in order, even with zero fields.

    Forward the result or error. No fields are moved or invalidated. For
    arity k the unrolled expansion uses at most O(1+k²) reference slots
    and work before inlining, excluding f. No heap storage is needed.
    """
    return _Unpack[R, *Ts, F=F].feed(f, fields)
