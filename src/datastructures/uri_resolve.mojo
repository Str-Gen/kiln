"""Resolve a URI reference against a scheme-qualified base."""
from std.collections import ImmSpan
from .uri import URIView
from .url import URLError
from .url_edit import _checked_size
from .uri_normalize import _URIOutput, _reduce_path


def _different(a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _]) -> Bool:
    if len(a) != len(b):
        return True
    for i in range(len(a)):
        if a[i] != b[i]:
            return True
    return False


def _merge(
    mut dest: _URIOutput,
    base: ImmSpan[UInt8, _],
    path: ImmSpan[UInt8, _],
    authority: Bool,
    strict: Bool,
) raises URLError:
    # Copy the base directory only, treating an empty authority path
    # as a single leading slash. Query and fragment never enter the path.
    var n = len(base)
    while n and base[n - 1] != 47:
        n -= 1
    var prefix = 1 if authority and not base else n
    var merged = _URIOutput(_checked_size(prefix, len(path)))
    if prefix > n:
        merged.put(47)
    else:
        merged.add(base[:n])
    merged.add(path)
    _reduce_path[1, False](
        dest, merged.data, authority=authority, strict=strict
    )


def resolve_uri[
    width: Int = 1
](
    base: ImmSpan[UInt8, _],
    reference: ImmSpan[UInt8, _],
    *,
    strict: Bool = False,
) raises URLError -> String:
    """Resolve to an owned ASCII URI in O(1+input bytes) time and space.

    Validate at byte widths 1 (default), 2, 4, 8, 16, 32 or 64.
    Borrow and validate the absolute base first, then the reference.
    Offset errors refer to the failing input. By default a repeated
    identical scheme is relative, encoded dots participate, unmatched
    parents survive, and an inherited path also undergoes dot removal.
    Strict mode replaces any explicit scheme, only reduces literal dots,
    discards unmatched parents and leaves an inherited path alone.
    No general percent normalization or network access.
    """
    var b = URIView[base.origin, width](base)
    var r = URIView[reference.origin, width](reference, allow_relative=True)
    var replace = r.scheme.present() and (
        strict or _different(b.scheme.encoded, r.scheme.encoded)
    )
    var dest = _URIOutput(max(len(base), len(reference)))
    if replace:
        dest.add(r.scheme.encoded)
    else:
        dest.add(b.scheme.encoded)
    dest.put(58)
    var inherit = not replace and not r.authority.present()
    var same_path = inherit and not r.path.encoded
    if not inherit:
        if r.authority.present():
            dest.add("//".as_bytes())
            dest.add(r.authority.encoded)
        _reduce_path[1, False](
            dest, r.path.encoded, authority=r.authority.present(), strict=strict
        )
    else:
        var authority = b.authority.present()
        if authority:
            dest.add("//".as_bytes())
            dest.add(b.authority.encoded)
        if same_path:
            if strict:
                dest.add(b.path.encoded)
            else:
                _reduce_path[1, False](
                    dest, b.path.encoded, authority=authority
                )
        elif r.path.encoded[0] == 47:
            _reduce_path[1, False](
                dest, r.path.encoded, authority=authority, strict=strict
            )
        else:
            _merge(dest, b.path.encoded, r.path.encoded, authority, strict)
    if r.query.present():
        dest.put(63)
        dest.add(r.query.encoded)
    elif same_path and b.query.present():
        dest.put(63)
        dest.add(b.query.encoded)
    if r.fragment.present():
        dest.put(35)
        dest.add(r.fragment.encoded)
    return dest.finish()
