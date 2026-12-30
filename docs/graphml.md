# GraphML output

This writer uses dense IDs and the standard Mojo Writer. Text is
UTF-8 under the [XML 1.0 fifth edition character rules](https://www.w3.org/TR/2008/REC-xml-20081126/#charsets).
Reject U+FFFE, U+FFFF and controls below U+0020 except HT, LF and
CR. A valid Mojo String already excludes unpaired surrogates.
Escape ampersand, both angle brackets and both quotes. Use numeric
character references for CR and for HT and LF inside attributes
to preserve values through XML whitespace normalization. Entity
spelling in the input is ordinary text. No raw markup is accepted.

## F269 · Declare typed keys

[Example](../examples/graphml_keys.mojo) · [Tests](../tests/test_graphml_keys.mojo)

`GraphMLSchema()` starts empty. `schema.add[T](scope, name)`
consumes a nonempty XML-compatible String and returns an owned
`GraphMLKey[T]`. Choose GraphMLScope.graph, node or edge.
Reject duplicate (scope, name) pairs and invalid text before
insertion. Scope is part of the name lookup. There is no removal.
Names are case-sensitive. Each key gets a global zero-based
`id()` in declaration order. `scope()` reports its domain.

| Mojo T | GraphML type |
|---|---|
| Bool | boolean |
| Int32 | int |
| Int or Int64 | long |
| Float32 | float |
| Float64 | double |
| String | string |

`len(schema)` and the key accessors take constant time. A schema
is move-only. Keys are constant-size copyable handles. They retain
a distinct shared identity token, so a move or later registration
preserves the association. Keeping keys past schema destruction
retains only the token. Do not edit private metadata.

Use `out.write(schema)` to append just the declarations, empty for
no keys. The pinned Dict preserves insertion order through growth.
Its next size is the next key ID. Iteration emits key0, key1 and
so on without sorting. For K fields and N total name bytes allow
O(1+K+N) storage and O(1+output bytes) traversal work. Insertion
takes expected amortized constant table work plus linear validation
and hashing in the name length. Charge rehashes and any key
comparisons separately. Collisions can make a lookup linear and
a rebuild quadratic in K. No borrowed text survives a call.
