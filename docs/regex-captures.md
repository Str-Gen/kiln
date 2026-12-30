# Byte regex captures

These operations use [ByteRegex](byte-regex.md) with its existing
byte grammar. They own offsets and retain no input borrows. Offsets
are half-open byte ranges, including on UTF-8 input.

## F229 · Capture numbers

[Example](../examples/regex_groups.mojo) · [Tests](../tests/test_regex_groups.mojo)

`group_count()` counts parenthesized subexpressions, excluding the
whole match. Number them from one in opening-parenthesis order.
`group_info(k)` returns a detached `RegexGroup` with `pattern` spanning
both parentheses and their contents, excluding any following quantifier.
`parent` is the enclosing number, zero at the top level. Zero and all
other invalid requests raise `RegexError.invalid_capture(k)`. A pattern
without groups, including the empty pattern, has count zero.

The parser opens a numbered record when pushing a frame, then records
its end before returning to the enclosing frame. Classes and escapes
consume their own syntax, so literal parentheses there never create
groups. The iterative stack handles deep nesting. Each entry is
opened and closed once, so compiling m bytes still takes O(m+1)
time and space. Both queries take O(1) time and space. The g
records take O(g+1) persistent space even if literal search can
discard the compiled automata.
