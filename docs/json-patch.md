# JSON Patch values and operations

These operations use [immutable JSON documents](json.md) and
[atomic edit plans](json-operations.md). See the [standards and
comparison scope](references.md#json-patch-comparisons).

## F337 · Structural equality

`json_equal(left, right, left_node=0, right_node=0)` borrows the
two selected subtrees for the call. Check both zero-based node IDs
in argument order or raise `JSONAccessError.invalid_node`. Then
reject any repeated decoded object name within either selected
subtree as `ambiguous_key`, even before an apparent mismatch. A
duplicate elsewhere in the document has no effect. The roots'
own member names are outside the comparison.

Require identical JSON types. Compare decoded strings without Unicode
normalization, arrays in order and objects by decoded name independent
of order. Empty arrays compare equal to one another, as do empty
objects. Compare decimal values exactly, including equivalence of
all signed zero spellings. Neither binary conversion nor a bound on
the exponent's numerical value is needed.

After trimming leading and trailing zero digits, a nonzero number is
determined by sign, significant digits and decimal scale. The scale
is its signed explicit exponent plus trailing zeros minus fractional
digits. To compare scales, begin with the difference of the two small
adjustments in a signed 128-bit accumulator. Add the signed difference
of the least significant exponent digits. If the result is not divisible
by ten, the scales differ. Otherwise divide by ten and repeat one
column to the left, taking missing digits as zero. Each step removes
a factor of ten from the remaining difference. The final carry must
be zero. Only offsets bounded by string length and two digits ever
need to fit the accumulator.

A preorder interval contains the entire selected subtree. Check
uniqueness by comparing each object's lookup table size with its
direct child count. Then process corresponding nodes iteratively,
pairing each array position or object name exactly once. For n nodes
and b bytes, expect O(1+n+b) time with ordinary hashing, O((1+m)
(1+n+b)) worst case for maximum object size m. The pending pairs use
O(1+n) space. Each decimal comparison needs O(1) scratch.

## F338 · Testing an edit precondition

`json_test(doc, path, value)` returns whether the selected subtree
equals the root of value by F337. An empty path selects the root.
Inputs are borrowed only for the call. A pointer error raises
`JSONTransferError.target`. An ambiguous comparison raises
`JSONTransferError.comparison`. A resolved but unequal value
returns false. Costs add [pointer resolution](json.md) and equality.
No document is copied or changed.

`JSONEdit.test(path, value)` owns both arguments. In an
[atomic batch](json-operations.md#f308--atomic-batches), the operation
checks the snapshot produced by all earlier steps. A false result
raises `JSONBatchError` at that command with reason `test_failed`.
Lookup and comparison errors retain their separate reasons. No
subsequent edit runs. Successful tests reuse the current snapshot.
Only when the entire plan contains no mutations is one final deep
copy necessary to detach the returned value. This includes empty
plans. The original source and all commands remain unchanged.
