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

## Second extension

F316 leaves four unstarted rows in the first extension. Use the
next eight to complete high-use text and graph operations before
adding reusable views and ordering policies. Each row owns an
independent model. Recheck coverage when starting a row.

| IDs | Four operations | Independent acceptance checks |
|---|---|---|
| F333–F336 | DOT identifiers and string tokens, scoped attribute defaults, directed and undirected edge chains, Graphviz document reader | Parse the writer's subset, distinguish quoted keywords, retain repeated edges and compare named adjacency and attributes with explicit tables |
| F337–F340 | JSON structural equality, patch test, edit-plan decoding and encoding | Reorder object fields, compare equivalent decimal spellings without rounding, reject malformed or ambiguous operations, replay encoded plans |
| F341–F344 | Windows drive and UNC decomposition, component traversal, lexical joining and normalization | Exercise root-relative and drive-relative paths, both separators, parent cancellation and UNC boundaries on every host without filesystem access |
| F345–F348 | Three-way padded zip, homogeneous multiway zip, row padding policy and bounded projection | Sweep ragged lengths and empty columns, compare explicit index tables, check aliasing, width tails and output sentinels |
| F349–F352 | Mixed-bound interval set insertion, removal, intersection and membership | Enumerate endpoints and intervening gaps, include touching open ends, singleton residues and disjoint components |
| F353–F356 | Tuple subsequences, concatenation, paired traversal and heterogeneous left fold | Compare direct field operations on empty and nested tuples, verify moves and lifetimes, require invalid field combinations to fail compilation |
| F357–F360 | Rearmable scope guards, initially inactive guards, conditional cleanup and checked resource replacement | Check lexical and error exits with ordered traces, disarm/rearm sequences, transfer, invalid replacements and exactly-once drops |
| F361–F364 | Comparator-based splitter selection, bucket lookup, stable scatter and sample sorting | Compare tagged records with stable insertion sort under ascending, descending and equivalence-class orders, including duplicate splitters and worker-count parity |

Use Boost.Graph, JSON, Filesystem, Range and Iterator, ICL, Fusion,
Scope and Sort as the corresponding reference families. Preserve
any documented comparison gaps when the host platform or operation
lacks an equivalent. Before F349, after completing F348, extend
this file again with F365–F396.

## Third extension

F348 leaves four unstarted rows. Prioritize operations on existing
owners that simplify common batch and traversal tasks. Reuse checked
access to stable identities and preserve ordered effects. The last
rows have more involved matching and ownership invariants.

| IDs | Four operations | Independent acceptance checks |
|---|---|---|
| F365–F368 | Dynamic bitset push, pop, unaligned block append and intersection test | Compare a list of booleans after every growth and shrink, check shifts across block ends, unused high bits, unequal lengths, unaligned sources and scalar versus SIMD results |
| F369–F372 | Graph relabeling, vertex-induced copy, reachable copy and transport of vertex and edge properties | Track both directions of vertex maps and original arc indices, compare ordered adjacency lists on loops, parallel edges, isolated vertices and invalid selections |
| F373–F376 | Prefix-based environment options, mapped environment names, quoted command splitting and option descriptions | Feed explicit name and value pairs without reading the process environment, exercise ignored and unknown names, quoting, precedence and wrapped text |
| F377–F380 | Pointer hash set with projected keys, duplicate-preserving insertion, extraction and transfer | Force collisions and distinct objects with equal keys, verify stable addresses and single ownership through growth, rejections and cross-policy moves |
| F381–F384 | Property tree child reversal, stable sibling sorting, erase by name and subtree cloning | Replay edits on nested ordered lists with repeated keys, retain unaffected IDs, verify removed handles, parent links, detached copies and deep chains |
| F385–F388 | Byte regex noncapturing groups, ASCII word boundaries, case-insensitive matching and counted repetition | Generate small languages with independent match tables, check embedded NUL, zero-length advances, capture precedence, malformed counts and expansion limits |
| F389–F392 | JSON Merge Patch value application, text input, sequential merge plans and generation of a patch between documents | Use RFC 7396 fixtures and flat ordered-pair models, distinguish null deletion from replacement, reject ambiguous keys, check nested edits and report unrepresentable target changes |
| F393–F396 | Intrusive list reversal, rotation, stable sorted merge and linked-list sort | Track node identities, forward and reverse links, duplicate order and empty owners against simple index sequences, with no payload movement |

Use Boost.DynamicBitset, Graph, ProgramOptions, Pointer Container,
PropertyTree, Regex, JSON and Intrusive for their matching operations.
Separate composed controls from direct counterparts. Keep gaps
explicit when there is no equivalent. Check actual exports and
headers at the start of each row. After F380, before F381, append
another eight rows beginning at F397.

## Fourth extension

The common range and table operations come first. The next rows
build on existing traversal results, byte windows, address values
and codecs. The last row extends the DOT reader only after endpoint
identity and lexical scope have their own tests.

| IDs | Four operations | Independent acceptance checks |
|---|---|---|
| F397–F400 | Borrowed heterogeneous Cartesian pairs, indexed access, product of three ranges and bounded projection | Compare nested loops on unequal sizes, reject overflow before traversal, exercise empty factors, move-only borrows, short outputs and visit order |
| F401–F404 | BiMap extraction from either side, checked pair replacement, swapping two partners and merge of disjoint relations | Maintain independent forward and reverse dictionaries, force both hash chains to collide, verify conflict preservation, representative keys and deletion after relocation |
| F405–F408 | LRU removal by key, least-recent eviction, capacity change and weight-budget change | Model recency as a list, compare exact eviction order and remaining weight for zero and maximal limits, count move-only drops and reject stale borrows |
| F409–F412 | Ordered breadth-first events, early-stop visitors, depth limits and predecessor-edge witnesses | Replay an explicit queue and color table, compare every event for self loops, cross and parallel edges, verify callback failure prefixes and exact source positions |
| F413–F416 | Incremental Base64 encoder, bounded decoder, URL-safe alphabet and optional padding with canonical tail checks | Compare whole-message outputs against pinned stdlib where supported, enumerate chunk boundaries, invalid alphabet positions, nonzero discarded bits and one-byte output windows |
| F417–F420 | IPv4 prefix values, IPv6 prefix values, canonical network formatting and batched prefix membership | Check each prefix length with independent byte masks and host-bit variations, exact text round trips, rejected lengths, misaligned tails and scalar versus SIMD membership |
| F421–F424 | Archive codecs for pairs, heterogeneous tuples, tagged alternatives and counted key-value tables | Compare fieldwise byte fixtures, every truncated prefix, invalid tags, duplicate keys, budget rollback and exactly-once drops during partial reads |
| F425–F428 | DOT port tokens, endpoint descriptors, edge-chain port retention and emission of port-qualified edges | Check quoted colons, compass spellings, omitted ports, endpoint reversal, strict-edge updates, scope isolation and reader-writer round trips |

Check Boost.Range, Iterator, Bimap, MultiIndex, Graph, Beast,
Asio and Serialization for the matching surfaces. Use synthetic
in-memory inputs only. Distinguish direct comparisons, explicit
compositions and gaps. After F412 and before F413 add eight more
rows beginning at F429.

## Fifth extension

Prioritize common lexical and set operations on existing owners.
Then cover missing component edits, borrowing and live caches.
The final two rows require identity and invalidation tests across
multiple related mutations. Confirm current exports before each row.

| IDs | Four operations | Independent acceptance checks |
|---|---|---|
| F429–F432 | Windows filename, parent path, stem and extension split, extension replacement | Compare lexical components on drive-relative and rooted paths, UNC shares, mixed trailing separators, dotfiles, Unicode and repeated dots. Check offsets against the original UTF-8 bytes |
| F433–F436 | HashSet union, intersection, difference and symmetric difference | Compare with pinned Set and sorted unique runs under forced collisions. Check representative selection, input preservation, self operands, tombstones and empty cases |
| F437–F440 | DynamicBitset difference, subset, proper subset and difference count | Enumerate short masks and compare independent per-bit scans. Check length preconditions, last-word padding, unaligned ranges, zero length and scalar versus SIMD results |
| F441–F444 | Encoded URI fragment edit, decoded text setter, removal and decoded byte output | Reparse edits with absent and empty fragments, embedded delimiters, encoded NUL, malformed escapes and UTF-8. Preserve all earlier components byte for byte |
| F445–F448 | Borrowed take-while, drop-while, paired split at the first rejection and run grouping by projected key | Use direct loops with callback logs, move-only payloads, reversed strides, empty and all-accepted ranges, exact stopping point and origin rejection checks |
| F449–F452 | LFU removal by key, victim transfer, capacity edits and explicit frequency reset | Replay a dictionary of frequencies and recency stamps. Verify exact ties before and after reset, limits zero and one, rejected changes, slot reuse and payload destruction |
| F453–F456 | Directed graph quotient by partition, loop policy, parallel aggregation and original arc witnesses | Group an explicit edge log by ordered class pairs. Verify gaps in labels, isolated classes, deterministic order, multiplicities and round trips to all originating row positions |
| F457–F460 | PropertyTree child rename, ordered relocation, cross-parent subtree move and detached subtree insertion | Compare a nested ordered model through random edits. Reject ancestor cycles and stale owners before mutation. Check duplicate-name lookup repair, stable IDs and deep iterative moves |

Use Boost.Filesystem, Unordered, DynamicBitset, URL, Range,
MultiIndex, Graph and PropertyTree as candidate controls. State
the scope of compositions and any missing controls. After F444
and before F445 extend again with eight rows beginning at F461.
