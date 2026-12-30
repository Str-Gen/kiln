# Blue0 continuation from F301

Follow the [persistent agreement](persistent.md) and
[shared checks](shared.md). These are candidate operations in ID
order. Use the [library inventory](../docs/boost.md) to check for
overlap again at the start of each row. Log substitutions before
implementation. Keep the [review index](../docs/roadmap.md#blue0-after-horizon)
separate from this queue. A place here does not indicate implementation.

## First extension

Prioritize common editing and traversal operations on existing owners.
Then add missing readers in dependency order. The final rows require
more ownership machinery and can be verified independently of the readers.

| IDs | Four operations | Independent acceptance checks |
|---|---|---|
| F301–F304 | URI encoded user, password, host and port edits with removal | Parse every edit, distinguish absent and empty fields, preserve path boundaries, reject malformed input without changes |
| F305–F308 | JSON pointer add with array append, copy, move and atomic edit batches | Replay on flat ordered pairs and lists, test escaped keys, shifts in one array, root changes and failure at each step |
| F309–F312 | Borrowed sliding windows, disjoint chunks, adjacent pairs and flattening | Compare nested loops on empty and ragged inputs, verify aliasing, width checks and rejected escaping borrows |
| F313–F316 | XML entity decoding, tokenization, nested property trees and serialization | Check independent mixed-content fixtures, escaped round trips, deep inputs and precise offsets, with no external resolution |
| F317–F320 | GraphML key declarations, node indexing, edge resolution and document reader | Permute XML records and IDs, test missing references, forward links, duplicate edges and round trips through the writer |
| F321–F324 | Intrusive treap hooks, priority insertion, range queries and unlink | Check heap and search invariants, exact addresses, tied priorities and destruction after every edit |
| F325–F328 | Hash-indexed owners, checked insertion, extraction and transfer | Force collisions and duplicate rejection, verify address stability through growth and count drops of move-only payloads |
| F329–F332 | Positional option binding, implicit values, style selection and typed notification | Check ambiguous options, precedence and failed conversions against explicit token and callback traces |

Reuse the corresponding Boost module for each overlap. For JSON
batch operations check individual pointer and container operations
where available. Document any missing direct counterpart and keep
independent native models for the rest. Before F317 starts, when
four rows remain, append another eight waves starting at F333.
