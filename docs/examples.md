# Examples by topic

The [examples directory](../examples) contains runnable clients.
[API contracts](.) give ownership rules, bounds and comparison limits.

For a quick change, run the [matching test and example](combined-checks.md#fast-iteration).
Run all examples with `pixi run example`. For one series, use
`pixi run example-e-series` or `pixi run example-f-series`.
[CPU comparisons](cross-cpu.md) and [Apple arm64 measurements](e-series/review-wave04.md)
describe the specific revisions and workloads tested.

## Choosing a SIMD width

```mojo
from std.sys import simd_width_of
from datastructures import DynamicBitSet

def main() raises:
    var flags = DynamicBitSet(130, True)
    comptime width = simd_width_of[UInt64]()
    print(flags.count[1](), flags.count[width]())  # 130 130
```

`pixi run example-dynamic-bitset` shows the same choice for an intersection.
A width is a lane count. The compiler specializes each call for its target.
[Timing by width](dynamic-bitset-simd.md) depends on operation and input size.
Check each numerical contract for floating-point options such as
`--fp-mode contract=off`.

## Example commands

| Task | Run after `pixi run` |
|---|---|
| [Use an aligned arena](alignment.md) | `example-aligned-arena` |
| [Roll back on failure](scope.md) | `example-scope-fail` |
| [Multiply a packed symmetric matrix](packed-matrix.md) | `example-symmetric-matvec` |
| [Handle deferred events](state-machine.md) | `example-state-deferral` |
| [Contract a pair of tensors](tensor-products.md) | `example-tensor-contraction` |
| [Detect weighted communities](community.md) | `example-louvain` |
| [Connect graph components](graph-augmentation.md) | `example-connecting-edges` |
| [Bypass articulation vertices](graph-augmentation.md#f206--bypassing-articulation-vertices) | `example-planar-augmentation` |
| [Split communities by edge betweenness](betweenness-clustering.md) | `example-betweenness-clustering` |
| [Replay a sampled tree](random-spanning-tree.md) | `example-random-spanning-tree` |
| [Route records into two outputs](bounded-selection.md) | `example-partition-copy` |
| [Resume a bounded copy](bounded-selection.md#f210--copy-if) | `example-copy-if` |
| [Feed a stateful sink](bounded-selection.md#f211--consume-via-callback) | `example-consume` |
| [Read shared records by reference](bounded-selection.md#f212--indirect-reads) | `example-indirected` |
| [Borrow records for an AVL tree](intrusive-avl.md#f213--hooks-and-ownership) | `example-intrusive-avl-hooks` |
| [Insert equivalent keys in stable order](intrusive-avl.md#f214--ordered-insertion) | `example-intrusive-avl-insert` |
| [Find an equivalent run](intrusive-avl.md#f215--equivalent-keys) | `example-intrusive-avl-equal-range` |
| [Unlink an AVL slot for reuse](intrusive-avl.md#f216--unlink-and-reuse) | `example-intrusive-avl-unlink` |
| [Bind two indices over the same slots](intrusive-hash.md#f217--independent-hooks) | `example-intrusive-hash-hooks` |
| [Check unique keys per index](intrusive-hash.md#f218--unique-insertion-and-detachment) | `example-intrusive-hash-insert` |
| [Visit a hash bucket](intrusive-hash.md#f219--lookup-and-buckets) | `example-intrusive-hash-lookup` |
| [Rebuild one index while retaining the other](intrusive-hash.md#f220--rehash-one-membership) | `example-intrusive-hash-rehash` |
| [Index properties by edge ID](property-maps.md#f221--edge-identities) | `example-edge-property` |
| [Borrow an application dictionary](property-maps.md#f222--application-keys) | `example-keyed-property` |
| [Transform assigned values](property-maps.md#f223--transformed-reads) | `example-transform-property` |
| [Route a write through two maps](property-maps.md#f224--composed-maps) | `example-compose-property` |
| [Pair unequal sequences with fills](zip-adapters.md#f225--padded-zip) | `example-padded-zip` |
| [Edit a third column in place](zip-adapters.md#f226--three-way-zip) | `example-zip-three` |
| [Keep a shared owner alive](zip-adapters.md#f227--shared-owner-traversal) | `example-shared-traversal` |
| [Retry a failed projection](zip-adapters.md#f228--fallible-indexed-projection) | `example-project-indexed` |
| [Read a group’s enclosing number](regex-captures.md#f229--capture-numbers) | `example-regex-groups` |
| [Inspect full-match captures](regex-captures.md#f230--captured-spans) | `example-regex-capture` |
| [Distinguish absent and empty groups](regex-captures.md#f231--optional-groups-in-searches) | `example-regex-optional` |
| [Expand matched fields into new text](regex-captures.md#f232--replacement-references) | `example-regex-expand` |
| [Replace an existing JSON subtree](json-edits.md#f233--replace-at-an-existing-pointer) | `example-json-replace` |
| [Insert an escaped object key](json-edits.md#f234--insert-a-new-member) | `example-json-insert-member` |
| [Insert before an array element](json-edits.md#f235--insert-an-array-element) | `example-json-insert-element` |
| [Remove a task and resolve its successor](json-edits.md#f236--erase-one-subtree) | `example-json-erase` |
| [Set or remove a URI scheme](uri-editor.md#f237--scheme) | `example-uri-scheme` |
| [Replace a URI authority](uri-editor.md#f238--authority) | `example-uri-authority` |
| [Protect path delimiters](uri-editor.md#f239--path) | `example-uri-path` |
| [Set a query and keep the fragment](uri-editor.md#f240--query) | `example-uri-query` |
| [Pull one LF-delimited record](line-filters.md#f241--pull-one-line) | `example-line-splitter` |
| [Select lines with an owned predicate](line-filters.md#f242--select-lines-in-order) | `example-line-selector` |
| [Rewrite once and drain in stages](line-filters.md#f243--rewrite-once-and-drain) | `example-line-writer` |
| [Flush filtered lines to a short sink](line-filters.md#f244--flush-a-complete-filter) | `example-line-filter` |
| [Keep stable objects in a fixed ring](pointer-ring.md#f245--store-stable-objects) | `example-pointer-ring` |
| [Transfer owners and recover evictions](pointer-ring.md#f246--transfer-with-eviction) | `example-pointer-ring-transfer` |
| [Rotate full and partial rings](pointer-ring.md#f247--rotate-either-ring) | `example-ring-rotation` |
| [Clone with a custom payload rule](pointer-ring.md#f248--clone-live-payloads) | `example-pointer-ring-clone` |
| [Keep the first row for each key](hash-batches.md#f249--insert-absent-rows) | `example-hash-insert-range` |
| [Resolve repeated keys in input order](hash-batches.md#f250--resolve-duplicates-in-input-order) | `example-hash-duplicates` |
| [Transfer nonconflicting hash entries](hash-batches.md#f251--merge-without-copying) | `example-hash-merge` |
| [Read map entries into a bounded buffer](hash-batches.md#f252--read-bounded-pages) | `example-hash-entry-cursor` |
| [Choose open or closed interval ends](continuous-intervals.md#f253--choose-the-endpoints) | `example-interval-bounds` |
| [Select measurements in a window](continuous-intervals.md#f254--test-membership-and-coverage) | `example-interval-membership` |
| [Check for a common point](continuous-intervals.md#f255--intersect-two-intervals) | `example-interval-intersection` |
| [Split an interval by removing a point](continuous-intervals.md#f256--subtract-an-interval) | `example-interval-difference` |
| [Meld queues and transfer handles](pairing-handles.md#f257--meld-queues-with-live-handles) | `example-pairing-meld` |
| [Change priority after a meld](pairing-handles.md#f258--update-after-meld) | `example-pairing-update` |
| [Erase a specific tied entry](pairing-handles.md#f259--erase-by-handle) | `example-pairing-erase` |
| [Read and expire handles](pairing-handles.md#f260--check-the-handle-lifetime) | `example-pairing-lifetime` |
| [Query a composite time slot](index-edits.md#f261--find-a-complete-key) | `example-index-composite` |
| [Omit trailing fields in a search](index-edits.md#f262--find-a-tuple-prefix) | `example-index-prefix` |
| [Edit a copy with conflict checks](index-edits.md#f263--modify-an-independent-copy) | `example-index-modify` |
| [Restore a move-only record](index-edits.md#f264--modify-in-place-with-rollback) | `example-index-rollback` |
| [Declare isolated vertices](graphviz.md#f265--node-statements) | `example-graphviz-nodes` |
| [Write a DOT multigraph](graphviz.md#f266--edges-and-full-documents) | `example-graphviz-edges` |
| [Escape literal labels](graphviz.md#f267--literal-labels) | `example-graphviz-label` |
| [Label parallel edges](graphviz.md#f268--property-writers) | `example-graphviz-properties` |
| [Declare typed graph properties](graphml.md#f269--declare-typed-keys) | `example-graphml-keys` |
| [Write XML node data](graphml.md#f270--write-node-records) | `example-graphml-nodes` |
| [Reference GraphML endpoints](graphml.md#f271--write-edge-records) | `example-graphml-edges` |
| [Serialize a complete GraphML document](graphml.md#f272--write-a-document) | `example-graphml-document` |
| [Inspect borrowed INFO tokens](property-info.md#f273--borrowed-tokens) | `example-info-tokens` |
| [Read nested settings](property-info.md#f274--read-a-nested-document) | `example-property-info` |
| [Decode escaped fragments](property-info.md#f275--escape-and-decode-fragments) | `example-info-escapes` |
| [Write duplicate settings](property-info.md#f276--write-a-document) | `example-write-property-info` |
| [Decode a digit run](parse-attributes.md#f277--capture-and-decode) | `example-parse-attribute` |
| [Return a heterogeneous tuple](parse-attributes.md#f278--tuples-and-branch-rollback) | `example-attribute-sequence` |
| [Parse an optional sign](parse-attributes.md#f279--optional-fields) | `example-attribute-optional` |
| [Extract repeated records](parse-attributes.md#f280--repeated-attributes) | `example-attribute-repeat` |
| [Read saved state IDs](state-history.md#f281--inspect-committed-history) | `example-state-snapshot` |
| [Restore a nested state](state-history.md#f282--restore-a-leaf) | `example-state-restore` |
| [Forget the last active leaf](state-history.md#f283--clear-saved-history) | `example-state-reset` |
| [Initialize states from the triggering event](state-history.md#f284--enter-with-the-triggering-event) | `example-state-entry` |
| [Change a live priority](signal-delivery.md#f285--change-a-live-priority) | `example-signal-priority` |
| [Deliver a notification once](signal-delivery.md#f286--a-single-invocation) | `example-signal-once` |
| [Limit nested callbacks](signal-delivery.md#f287--bound-nested-emission) | `example-signal-depth` |
| [Finish a nested exchange](signal-delivery.md#f288--disconnect-after-delivery) | `example-signal-retire` |
| [Find a typed alignment boundary](aligned-scratch.md#f289--partition-at-typed-boundaries) | `example-typed-alignment` |
| [Lay out a padded record](aligned-scratch.md#f290--compute-a-checked-layout) | `example-checked-layout` |
| [Initialize a prefix of aligned storage](aligned-scratch.md#f291--manage-a-live-prefix) | `example-aligned-scratch` |
| [Retain bounded scratch capacity](aligned-scratch.md#f292--grow-and-reuse-scratch-storage) | `example-scratch-reuse` |
| [Call with borrowed fields](tuple-calls.md#f293--unpack-borrowed-fields) | `example-tuple-unpack` |
| [Permute a heterogeneous tuple](tuple-calls.md#f294--permute-owned-arguments) | `example-tuple-permutation` |
| [Bind a tuple of arguments](tuple-calls.md#f295--bind-a-tuple-prefix) | `example-tuple-partial` |
| [Adapt a function to one tuple](tuple-calls.md#f296--fuse-the-call-signature) | `example-tuple-fused` |
| [Choose midpoint samples](sample-sort.md#f297--choose-reproducible-splitters) | `example-sample-splitters` |
| [Count values in ordered bands](sample-sort.md#f298--count-values-by-bucket) | `example-bucket-counts` |
| [Group movable records by key](sample-sort.md#f299--scatter-into-contiguous-buckets) | `example-sample-scatter` |
| [Sort tagged rows with a worker budget](sample-sort.md#f300--sort-by-projected-scalar-keys) | `example-sample-sort` |
| [Change the user and drop userinfo](uri-fields.md#f301--encoded-user) | `example-uri-user` |
| [Preserve empty passwords](uri-fields.md#f302--encoded-password) | `example-uri-password` |
| [Replace a bracketed host](uri-fields.md#f303--encoded-host) | `example-uri-host` |
| [Edit a port without losing leading zeros](uri-fields.md#f304--port-spelling) | `example-uri-port` |
| [Add a member or insert an element](json-operations.md#f305--add-at-a-pointer) | `example-json-add` |
| [Duplicate an existing subtree](json-operations.md#f306--copy-a-subtree) | `example-json-copy` |
| [Move to a post-removal index](json-operations.md#f307--move-a-subtree) | `example-json-move` |
| [Apply a reusable JSON plan](json-operations.md#f308--atomic-batches) | `example-json-apply` |
| [Borrow overlapping windows](span-groups.md#f309--sliding-windows) | `example-sliding-windows` |
| [Split into disjoint chunks](span-groups.md#f310--disjoint-chunks) | `example-chunks` |
| [Borrow adjacent pairs](span-groups.md#f311--adjacent-pairs) | `example-adjacent-pairs` |
| [Traverse ragged rows](span-groups.md#f312--flatten-one-level) | `example-flatten` |
| [Decode XML references once](property-xml.md#f313--decode-character-and-entity-references) | `example-xml-entities` |
| [Borrow XML tokens and inspect offsets](property-xml.md#f314--borrow-xml-tokens) | `example-xml-tokens` |
| [Read mixed XML content in order](property-xml.md#f315--read-one-document) | `example-property-xml` |
| [Serialize a property tree to XML](property-xml.md#f316--write-canonical-xml) | `example-write-property-xml` |
| [Index GraphML keys and validate defaults](read-graphml.md#f317--index-key-declarations) | `example-graphml-declarations` |
| [Number declared GraphML vertices](read-graphml.md#f318--number-declared-vertices) | `example-graphml-nodes-in` |
| [Resolve forward GraphML edges](read-graphml.md#f319--resolve-edges-after-numbering-vertices) | `example-graphml-topology` |
| [Read a typed GraphML document](read-graphml.md#f320--read-a-complete-typed-graph) | `example-read-graphml` |
| [Claim fixed treap records](intrusive-treap.md#f321--fixed-records-and-claims) | `example-intrusive-treap-hooks` |
| [Insert jobs with explicit priorities](intrusive-treap.md#f322--priority-insertion) | `example-intrusive-treap-insert` |
| [Scan treap intervals and select ranks](intrusive-treap.md#f323--ranges-and-positions) | `example-intrusive-treap-range` |
| [Detach and reuse a treap slot](intrusive-treap.md#f324--physical-unlink-and-reuse) | `example-intrusive-treap-unlink` |
| [Adopt a table of unique owners](pointer-hash.md#f325--fixed-payload-addresses) | `example-pointer-hash-map` |
| [Keep a rejected owner](pointer-hash.md#f326--checked-insertion-and-exchange) | `example-pointer-hash-insert` |
| [Extract a stored key and owner](pointer-hash.md#f327--extraction) | `example-pointer-hash-extract` |
| [Transfer nonconflicting owners](pointer-hash.md#f328--transfer-and-merge) | `example-pointer-hash-transfer` |
| [Name positional arguments](program-options.md#f329--named-positional-arguments) | `example-option-positions` |
| [Distinguish omitted and implicit values](program-options.md#f330--implicit-command-line-values) | `example-option-implicit` |
| [Choose the command-line syntax](program-options.md#f331--compile-time-option-styles) | `example-option-style` |
| [Deliver converted option values](program-options.md#f332--typed-notifications) | `example-option-notify` |
| [Tokenize quoted DOT names](read-graphviz.md#f333--tokens-and-identifiers) | `example-dot-tokens` |
| [Inherit DOT settings](read-graphviz.md#f334--scoped-attributes) | `example-dot-defaults` |
| [Build named edge chains](read-graphviz.md#f335--named-nodes-and-chains) | `example-dot-chains` |
| [Read a graph with nested defaults](read-graphviz.md#f336--graphviz-documents) | `example-read-graphviz` |
| [Compare JSON subtrees exactly](json-patch.md#f337--structural-equality) | `example-json-equal` |
| [Guard an edit with a JSON test](json-patch.md#f338--testing-an-edit-precondition) | `example-json-test` |
| [Read a JSON Patch plan](json-patch.md#f339--decoding-a-patch) | `example-json-decode-patch` |
| [Emit bounded JSON Patch text](json-patch.md#f340--encoding-a-patch) | `example-json-encode-patch` |
| [Decompose Windows drive and share names](windows-path.md#f341--drive-and-network-roots) | `example-windows-path` |
| [Borrow filename components](windows-path.md#f342--borrowed-components) | `example-windows-parts` |
| [Join a drive-relative suffix](windows-path.md#f343--joining-paths) | `example-windows-join` |
| [Normalize paths without filesystem access](windows-path.md#f344--lexical-normalization) | `example-windows-normal` |
| [Pad three heterogeneous columns](zip-adapters.md#f345--padded-triples) | `example-padded-zip-three` |
| [Write through a dynamic zip](zip-adapters.md#f346--multiway-zip) | `example-zip-columns` |
| [Generate fills by row and column](zip-adapters.md#f347--padding-policies) | `example-padded-columns` |
| [Project rows into bounded pages](zip-adapters.md#f348--bounded-row-projection) | `example-project-rows` |
| [Join open and closed intervals](continuous-sets.md#f349--canonical-insertion) | `example-continuous-set` |
| [Cut out an open interval](continuous-sets.md#f350--removal-and-splitting) | `example-continuous-remove` |
| [Intersect disjoint ranges](continuous-sets.md#f351--whole-set-intersection) | `example-continuous-intersection` |
| [Count covered points](continuous-sets.md#f352--membership) | `example-continuous-membership` |
| [Keep a slice of move-only fields](tuple-sequences.md#f353--contiguous-subsequences) | `example-tuple-slice` |
| [Inspect two tuples through one view](tuple-sequences.md#f354--join-two-borrowed-tuples) | `example-tuple-join` |
| [Find changed fields](tuple-sequences.md#f355--traverse-pairs-of-fields) | `example-tuple-pairs` |
| [Change the state type at each step](tuple-sequences.md#f356--fold-heterogeneous-fields-from-the-left) | `example-tuple-fold` |
| [Rearm a guard after an exit](scope.md#f357--rearm-an-action) | `example-scope-rearm` |
| [Activate cleanup after acquisition](scope.md#f358--start-inactive) | `example-scope-inactive` |
| [Check for pending changes before committing](scope.md#f359--conditional-cleanup) | `example-scope-condition` |
| [Keep a valid resource after rejection](scope.md#f360--check-a-replacement-before-release) | `example-checked-resource` |
| [Sample by a record comparator](sample-sort.md#f361--sample-by-comparator) | `example-ordered-splitters` |
| [Find a bucket under a custom order](sample-sort.md#f362--look-up-a-bucket-by-comparator) | `example-ordered-buckets` |
| [Group by a projected comparator key](sample-sort.md#f363--group-records-by-comparator) | `example-ordered-scatter` |
| [Sort records by a custom order](sample-sort.md#f364--stable-sorting-by-comparator) | `example-sample-sort-by` |
| [Append one flag at a word boundary](dynamic-bitset.md#f365--grow-by-one-bit) | `example-bit-push` |
| [Remove the last flag](dynamic-bitset.md#f366--remove-the-final-bit) | `example-bit-pop` |
| [Keep a header while appending packed fields](dynamic-bitset.md#f367--append-packed-blocks) | `example-bit-append` |
| [Test for shared positions across different lengths](dynamic-bitset.md#f368--detect-a-shared-bit) | `example-bit-intersects` |
| [Relabel graph vertices](graph-copy.md#f369--relabel-the-full-graph) | `example-relabel-graph` |
| [Copy a vertex selection](graph-copy.md#f370--copy-a-vertex-induced-subgraph) | `example-induced-graph` |
| [Copy reachable rows](graph-copy.md#f371--copy-vertices-reachable-from-a-source) | `example-reachable-graph` |
| [Transport graph properties](graph-copy.md#f372--transport-vertex-and-arc-properties) | `example-graph-properties` |
| [Collect prefixed settings](program-options.md#f373--environment-options-by-prefix) | `example-environment-options` |
| [Map environment names](program-options.md#f374--map-environment-names) | `example-mapped-environment` |
| [Split a quoted command](program-options.md#f375--split-quoted-command-arguments) | `example-split-command-line` |
| [Format option help](program-options.md#f376--describe-registered-options) | `example-option-help` |
| [Index owners by a projected key](pointer-hash.md#f377--index-an-owner-by-a-projected-key) | `example-pointer-hash-set` |
| [Retry a rejected owner](pointer-hash.md#f378--keep-rejected-owners) | `example-pointer-set-insert` |
| [Extract and reindex an object](pointer-hash.md#f379--recover-an-object-and-its-stored-key) | `example-pointer-set-extract` |
| [Transfer from IDs to names](pointer-hash.md#f380--transfer-between-owner-sets) | `example-pointer-set-transfer` |
| [Reverse direct children](property-tree.md#f381--reverse-the-children-of-one-node) | `example-reverse-children` |
| [Sort siblings stably](property-tree.md#f382--sort-siblings-stably) | `example-sort-children` |
| [Remove children by name](property-tree.md#f383--erase-all-children-with-one-name) | `example-erase-children` |
| [Clone a detached subtree](property-tree.md#f384--clone-a-detached-subtree) | `example-clone-subtree` |
| [Group without captures](byte-regex.md#f385--noncapturing-groups) | `example-regex-noncapturing` |
| [Match at an ASCII word boundary](byte-regex.md#f386--ascii-word-boundaries) | `example-regex-boundaries` |
| [Ignore ASCII case](byte-regex.md#f387--ascii-case-insensitive-patterns) | `example-regex-ignore-case` |
| [Limit a counted repetition](byte-regex.md#f388--counted-repetition) | `example-regex-counts` |
| [Merge a JSON document](json-merge.md#f389--merge-a-document) | `example-json-merge-patch` |
| [Apply a UTF-8 merge patch](json-merge.md#f390--merge-utf-8-input) | `example-json-merge-text` |
| [Apply a sequence of merge patches](json-merge.md#f391--apply-a-sequence-of-merge-patches) | `example-json-merge-all` |
| [Generate a merge patch](json-merge.md#f392--generate-a-merge-patch) | `example-json-merge-diff` |
| [Reverse one intrusive order](intrusive.md#f393--reverse-a-list) | `example-intrusive-reverse` |
| [Rotate from either endpoint](intrusive.md#f394--rotate-a-list) | `example-intrusive-rotate` |
| [Merge ordered intrusive groups](intrusive.md#f395--merge-two-ordered-lists) | `example-intrusive-merge` |
| [Sort intrusive records stably](intrusive.md#f396--sort-one-linked-list) | `example-intrusive-sort` |
| [Pair strided ranges without copying](cartesian.md#f397--pair-two-ranges) | `example-cartesian-pairs` |
| [Invert a Cartesian row number](cartesian.md#f398--convert-positions-and-coordinates) | `example-cartesian-index` |
| [Traverse triples in nested-loop order](cartesian.md#f399--product-of-three-ranges) | `example-cartesian-triples` |
| [Write a page of Cartesian projections](cartesian.md#f400--write-a-bounded-page) | `example-project-product` |
| [Recover both stored keys](bimap.md#f401--extract-a-stored-relation) | `example-bimap-extract` |
| [Replace a whole relation](bimap.md#f402--replace-a-whole-relation) | `example-bimap-replace` |
| [Exchange partners without copying](bimap.md#f403--swap-partners) | `example-bimap-swap` |
| [Merge nonconflicting pairs](bimap.md#f404--merge-disjoint-relations) | `example-bimap-merge` |
| [Invalidate a cache entry](cache-edits.md#f405--remove-a-binding) | `example-cache-remove` |
| [Evict the least recent key](cache-edits.md#f406--evict-the-oldest-entry) | `example-cache-pop-lru` |
| [Reduce a live cache limit](cache-edits.md#f407--change-the-count-limit) | `example-cache-capacity` |
| [Recover a weighted eviction prefix](cache-edits.md#f408--change-the-weight-budget) | `example-cache-budget` |
| [Collect ordered breadth-first events](bfs-events.md#f409--collect-ordered-events) | `example-collect-bfs-events` |
| [Cancel a BFS visitor](bfs-events.md#f410--stop-a-visitor) | `example-bfs-events` |
| [Limit BFS depth](bfs-events.md#f411--bound-the-depth) | `example-bfs-depth` |
| [Recover exact discovery edges](bfs-events.md#f412--retain-predecessor-edges) | `example-bfs-predecessors` |
| [Encode across byte windows](base64.md#f413--encode-across-byte-windows) | `example-base64-encoder` |
| [Decode strict Base64](base64.md#f414--decode-bounded-output) | `example-base64-decoder` |
| [Choose the URL-safe alphabet](base64.md#f415--choose-an-alphabet) | `example-base64-url` |
| [Finish unpadded groups](base64.md#f416--optional-padding-and-canonical-tails) | `example-base64-padding` |
| [Construct IPv4 networks](ip-network.md#f417--ipv4-prefixes) | `example-ipv4-network` |
| [Compare IPv6 prefixes](ip-network.md#f418--ipv6-prefixes) | `example-ipv6-network` |
| [Format and parse network text](ip-network.md#f419--canonical-text-and-short-destinations) | `example-format-network` |
| [Write prefix membership flags](ip-network.md#f420--batched-membership) | `example-network-matches` |
| [Encode a pair](archive.md#f421--pairs) | `example-archive-pair` |
| [Compose heterogeneous fields](archive.md#f422--heterogeneous-tuples) | `example-archive-tuple` |
| [Select a tagged alternative](archive.md#f423--tagged-alternatives) | `example-archive-variant` |
| [Restore a counted dictionary](archive.md#f424--counted-dictionaries) | `example-archive-table` |
| [Tokenize DOT colons](read-graphviz.md#f425--port-separators) | `example-dot-colon` |
| [Parse a quoted port](read-graphviz.md#f426--endpoint-descriptors) | `example-dot-endpoint` |
| [Resolve ports on edge chains](read-graphviz.md#f427--port-qualified-edge-chains) | `example-dot-port-chains` |
| [Write a flattened DOT document](read-graphviz.md#f428--emit-a-flattened-document) | `example-write-dot-document` |
| [Borrow a Windows filename](windows-path.md#f429--filename) | `example-windows-filename` |
| [Find the Windows parent path](windows-path.md#f430--parent-path) | `example-windows-parent` |
| [Split a Windows extension](windows-path.md#f431--stem-and-extension) | `example-windows-extension` |
| [Step a stiff system](stiff-steps.md) | `example-rosenbrock4` |
| [Estimate weighted quantiles together](quantile-markers.md) | `example-weighted-quantiles` |
| [Read and write typed records](archive.md) | `example-archive-record` |
| [Transfer a batch between endpoints](handoff.md) | `example-spsc-batch` |
| [Integrate at observation times](adaptive-integration.md) | `example-integrate-times` |
| [Generate a lazy sequence](substitution.md) | `example-generated` |
| [Read two buffers as one](borrowed.md) | `example-joined-view` |
| [Chain two typed functions](function-adapters.md) | `example-flow` |
| [Query a lower or upper tail](streaming-tails.md) | `example-tail-quantile` |
| [Merge weighted moments](weighted-moments.md) | `example-weighted-kurtosis` |
| [Fill a bounded sequence](sequence-builder.md) | `example-generate-values` |
| [Visit heterogeneous records by type](variant-collection.md) | `example-visit-segments` |
| [Combine clean and noisy streams](signal-metrics.md) | `example-centered-snr` |
| [Add log probabilities](log-transforms.md) | `example-logsumexp` |
| [Evaluate a perturbed power](elementary-differences.md) | `example-pow1p` |
| [Decode malformed UTF-8](stream-text.md#f189f192--unicode-recovery) | `example-utf8-to-utf32` |
| [Keep two orderings over the same records](intrusive.md) | `example-intrusive-hooks` |
| [Transfer a range of owners](pointer-container.md) | `example-pointer-transfer` |
| [Round a decimal product and sum once](decimal64.md) | `example-decimal-fma` |
| [Normalize a path](posix-path.md) | `example-path-normalize` |
| [Choose a grammar alternative](byte-parser.md) | `example-parse-choice` |
| [Rewrite matched ranges](byte-parser.md#searching-and-editing) | `example-parse-transform` |
| [Take an integer square root](big-integer.md) | `example-big-sqrt` |
| [Inspect a binary64 value exactly](big-rational.md) | `example-fraction-float` |
| [Choose a common clock period](static-ratio.md) | `example-ratio-gcd` |
| [Round a 128-bit quotient](integer-128.md) | `example-rounded-division` |
| [Reuse a format pattern](positional-format.md) | `example-positional-format` |
| [Join values into a writer](positional-format.md#writing-a-sequence) | `example-write-join` |
| [Quote a path](text-fields.md) | `example-quote-path` |
| [Read an IPv6 literal](ip-address.md) | `example-ipv6-address` |
| [Report incremental progress](elapsed-time.md) | `example-progress-display` |
| [Read and combine settings](program-options.md) | `example-option-values` |
| [Parse typed columns](field-conversion.md) | `example-convert-column` |
| [Normalize line endings](byte-streams.md) | `example-newline-filter` |
| [Navigate a document](property-tree.md) | `example-property-path` |
| [Resolve a relative reference](url-editing.md) | `example-resolve-uri` |
| [Update a heap priority](addressable-storage.md) | `example-addressable-fibonacci-heap` |
| [Find an extremal mean cycle](graph-metrics.md) | `example-mean-cycle` |
| [Simplify a line](polyline-geometry.md) | `example-simplify-polyline` |
| [Convert image pixels](color.md) | `example-rgb-gray` |
| [Project histogram axes](multidimensional-histograms.md) | `example-histogram-project` |
| [Bound a polynomial](real-intervals.md) | `example-interval-horner` |
| [Evaluate elliptic functions](elliptic-integrals.md) | `example-jacobi-elliptic` |
| [Compute a count quantile](count-distributions.md) | `example-hypergeometric-distribution` |
| [Compute a noncentral tail](noncentral-distributions.md) | `example-noncentral-t-distribution` |
| [Generate simulation words](random-words.md) | `example-splitmix64` |
| [Minimize an objective on an interval](objective-minimization.md) | `example-brent-minimum` |
| [Solve a triangular system](banded-triangular.md) | `example-triangular-solve` |
| [Multiply complex sparse matrices](complex-sparse.md) | `example-complex-product` |
| [Accumulate a sum condition number](conditioning.md) | `example-summation-condition` |
| [Estimate the conditioning of a function](conditioning.md) | `example-evaluation-condition` |
| [Compute an arithmetic–geometric mean](conditioning.md) | `example-agm` |
| [Expand a centered fraction](conditioning.md) | `example-centered-fraction` |
| [Build exact factorials and double factorials](exact-counting.md) | `example-big-factorial` |
| [Multiply rising or falling integer factors](exact-counting.md) | `example-shifted-factorial` |
| [Compute an exact binomial coefficient](exact-counting.md) | `example-binomial-coefficient` |
| [Return consecutive Fibonacci numbers](exact-counting.md) | `example-fibonacci` |
| [Evaluate a centered B-spline and its derivatives](uniform-splines.md) | `example-cardinal-b-spline` |
| [Interpolate uniform samples with a quadratic spline](uniform-splines.md) | `example-uniform-quadratic-spline` |
| [Evaluate a quintic spline and both derivatives](uniform-splines.md) | `example-uniform-quintic-spline` |
| [Share a barycentric weight table across coordinates](uniform-splines.md) | `example-vector-barycentric` |
| [Draw Laplace noise](law-sampling.md) | `example-laplace-sampler` |
| [Sample a Cauchy law](law-sampling.md) | `example-cauchy-sampler` |
| [Draw from a lognormal law](law-sampling.md) | `example-lognormal-sampler` |
| [Choose a phase and waiting time](law-sampling.md) | `example-hyperexponential-sampler` |
| [Expand an Engel series](alternative-quadrature.md) | `example-engel-expansion` |
| [Recover a Lüroth cylinder](alternative-quadrature.md) | `example-luroth-expansion` |
| [Integrate over the unit square](alternative-quadrature.md) | `example-unit-square` |
| [Estimate a box integral](alternative-quadrature.md) | `example-monte-carlo-box` |
| [Find an ellipse perimeter with RG](elliptic-complements.md) | `example-ellint-rg` |
| [Compute complete and incomplete D](elliptic-complements.md) | `example-ellint-d` |
| [Compare Jacobi zeta across periods](elliptic-complements.md) | `example-jacobi-zeta` |
| [Track the advance of Heuman’s lambda](elliptic-complements.md) | `example-heuman-lambda` |
| [Select a weighted boundary row](weighted-tails.md) | `example-weighted-tail-cut` |
| [Average whole tail observations](weighted-tails.md) | `example-weighted-tail-mean` |
| [Track associated tail columns](weighted-tails.md) | `example-weighted-tail-variates` |
| [Interpolate at the exact requested mass](weighted-tails.md) | `example-coherent-tail` |
| [Convert integers to floating point](float-conversion.md) | `example-integer-to-float` |
| [Check floating-point narrowing](float-conversion.md) | `example-float-narrowing` |
| [Choose exact or saturating casts](float-conversion.md) | `example-float-cast-mode` |
| [Inspect active conversion lanes](float-conversion.md) | `example-float-cast-lanes` |
| [Address a tile with signed coordinates](indexed-tensor.md) | `example-indexed-tensor` |
| [Reverse a tensor axis](indexed-tensor.md) | `example-reversed-tensor` |
| [Take a signed tensor slice](indexed-tensor.md) | `example-signed-tensor-slice` |
| [Borrow a plane from a tensor](indexed-tensor.md) | `example-tensor-plane` |
| [Delete a row and column for an exact minor](exact-matrix.md) | `example-exact-minor` |
| [Expand a determinant by cofactors](exact-matrix.md) | `example-exact-cofactors` |
| [Compute an adjugate with its determinant](exact-matrix.md) | `example-exact-adjugate` |
| [Invert an integer matrix over the rationals](exact-matrix.md) | `example-exact-inverse` |
| [Reuse a histogram matching map](intensity.md) | `example-histogram-match` |
| [Match BGRA to an RGB reference](intensity.md) | `example-color-histogram-match` |
| [Limit contrast with an integer cap](intensity.md) | `example-clipped-histogram` |
| [Interpolate local equalizers](intensity.md) | `example-adaptive-equalization` |
| [Coordinate and mixed seeds](mixed-jet.md) | `example-mixed-jet` |
| [Product and quotient rules](mixed-jet.md) | `example-mixed-product` |
| [Composition with a cubic](mixed-jet.md) | `example-mixed-composition` |
| [Hessian batches](mixed-jet.md) | `example-jet-hessian` |
| [Exponential decay](interval-elementary.md) | `example-interval-exp` |
| [Log likelihood](interval-elementary.md) | `example-interval-log` |
| [Sine extrema](interval-elementary.md) | `example-interval-sin` |
| [Horizontal reach](interval-elementary.md) | `example-interval-cos` |
| [Classify mixed coordinates](mixed-histogram.md) | `example-mixed-axes` |
| [Count with per-axis flow flags](mixed-histogram.md) | `example-mixed-histogram` |
| [Account for discarded histogram bins](mixed-histogram.md) | `example-mixed-slice` |
| [Reorder and project mixed histograms](mixed-histogram.md) | `example-mixed-projection` |
| [Signed 128-bit strings](integer-text.md) | `example-signed-128-text` |
| [Unsigned 128-bit strings](integer-text.md) | `example-unsigned-128-text` |
| [Parsing 128-bit prefixes](integer-text.md) | `example-parse-128` |
| [Bounded 128-bit output](integer-text.md) | `example-format-128` |
| [Signed zeros and diagnostics](decimal-special.md) | `example-decimal-special` |
| [Decimal classification and counts](decimal-special.md) | `example-decimal-classify` |
| [Numeric and total order](decimal-special.md) | `example-decimal-order` |
| [Decimal special arithmetic](decimal-special.md) | `example-decimal-arithmetic` |
| [Application-defined dimensions](custom-dimensions.md) | `example-dimension-system` |
| [Derived dimension algebra](custom-dimensions.md) | `example-dimension-algebra` |
| [Exact unit conversion](custom-dimensions.md) | `example-exact-unit` |
| [Mixed rational quantities](custom-dimensions.md) | `example-mixed-quantity` |
| [Signed sparse diagonals](sparse-transforms.md) | `example-csr-diagonal` |
| [Scale observations by row](sparse-transforms.md) | `example-csr-scale-rows` |
| [Sparse column weights](sparse-transforms.md) | `example-csr-scale-columns` |
| [Apply a transposed sparse matrix](sparse-transforms.md) | `example-csr-transpose-product` |
| [Inspect solved stages](rosenbrock-control.md) | `example-rosenbrock-trial` |
| [Compare error norms](rosenbrock-control.md) | `example-rosenbrock-error` |
| [Control a stiff advance](rosenbrock-control.md) | `example-rosenbrock-control` |
| [Sample the cubic and its slope](rosenbrock-control.md) | `example-rosenbrock-dense` |
| [Combine regions](orthogonal-overlay.md) | `example-orthogonal-union` |
| [Measure an intersection](orthogonal-overlay.md) | `example-orthogonal-intersection` |
| [Subtract a courtyard](orthogonal-overlay.md) | `example-orthogonal-difference` |
| [Compare floor plans](orthogonal-overlay.md) | `example-orthogonal-xor` |
| [Measure spherical distances](spherical-paths.md) | `example-spherical-distance` |
| [Find departure and arrival headings](spherical-paths.md) | `example-spherical-bearing` |
| [Sample a transpacific arc](spherical-paths.md) | `example-spherical-interpolation` |
| [Project onto a short route](spherical-paths.md) | `example-cross-track` |
| [Count hot days](threshold-tails.md) | `example-threshold-tail` |
| [Measure pooled shortfalls](threshold-tails.md) | `example-mean-excess` |
| [Fit an excess model](threshold-tails.md) | `example-tail-fit` |
| [Estimate return levels](threshold-tails.md) | `example-return-level` |
| [Find spectral peaks](fourier-transforms.md) | `example-fft-plan` |
| [Remove a DC component](fourier-transforms.md) | `example-inverse-fft` |
| [Filter alternating noise](fourier-transforms.md) | `example-real-fft` |
| [Multiply polynomials](fourier-transforms.md) | `example-linear-convolution` |
| [Track temperature bins](growing-histograms.md) | `example-growing-integer` |
| [Grow a latency grid](growing-histograms.md) | `example-growing-regular` |
| [Count event types](growing-histograms.md) | `example-growing-category` |
| [Rebase an index after growth](growing-histograms.md) | `example-batch-growth` |
| [Simulate biased sensor energy](noncentral-samplers.md) | `example-noncentral-chi-squared-sampler` |
| [Estimate F exceedances](noncentral-samplers.md) | `example-noncentral-f-sampler` |
| [Split signal and background](noncentral-samplers.md) | `example-noncentral-beta-sampler` |
| [Replay shifted Student statistics](noncentral-samplers.md) | `example-noncentral-t-sampler` |
| [Inspect adjacent single-precision values](hex-float.md) | `example-hex-float32` |
| [Inspect a stored tenth](hex-float.md) | `example-hex-float64` |
| [Write a bounded hexadecimal field](hex-float.md) | `example-format-hex-float` |
| [Parse two precisions](hex-float.md) | `example-parse-hex-float` |
| [Read signed Sobel planes](image-derivatives.md) | `example-sobel-gradient` |
| [Recover quadratic curvature](image-derivatives.md) | `example-sobel-hessian` |
| [Measure saddle curvature](image-derivatives.md) | `example-hessian-response` |
| [Compare an edge with a corner](image-derivatives.md) | `example-harris-response` |
| [Enclose positive and negative sinh](interval-hyperbolic.md) | `example-interval-sinh` |
| [Include the interior cosh minimum](interval-hyperbolic.md) | `example-interval-cosh` |
| [Bound a saturated tanh](interval-hyperbolic.md) | `example-interval-tanh` |
| [Enclose radian angles](interval-hyperbolic.md) | `example-interval-atan` |
| [Compose image maps](image-sampling.md) | `example-image-affine` |
| [Inspect a half-pixel tie](image-sampling.md) | `example-nearest-gray` |
| [Keep a fractional intensity](image-sampling.md) | `example-bilinear-gray` |
| [Rotate a grayscale image](image-sampling.md) | `example-resample-gray` |
| [Cancel an overwide signed product](wide-products.md) | `example-signed-multiply-add` |
| [Compute two large row offsets](wide-products.md) | `example-unsigned-multiply-add` |
| [Scale a signed word with ties to even](wide-products.md) | `example-signed-product-division` |
| [Retain the adjustment on an unsigned ratio](wide-products.md) | `example-unsigned-product-division` |
| [Bound the delivery rate from below](binomial-inference.md) | `example-binomial-lower-bound` |
| [Bound a defect rate after zero defects](binomial-inference.md) | `example-binomial-upper-bound` |
| [Find an exact central interval](binomial-inference.md) | `example-binomial-interval` |
| [Test a batch of null probabilities](binomial-inference.md) | `example-binomial-test` |
| [Solve a unit lower triangle](csr-solve.md) | `example-csr-lower-solve` |
| [Back-substitute an upper triangle](csr-solve.md) | `example-csr-upper-solve` |
| [Solve the transposed system](csr-solve.md) | `example-csr-transpose-solve` |
| [Solve five columns at once](csr-solve.md) | `example-csr-batch-solve` |
| [Smooth across a periodic seam](circular-transforms.md) | `example-circular-convolution` |
| [Recover a periodic delay](circular-transforms.md) | `example-circular-correlation` |
| [Match a finite template](circular-transforms.md) | `example-linear-correlation` |
| [Separate DC and Nyquist energy](circular-transforms.md) | `example-energy-spectrum` |
| [Group hours into six-hour blocks](mixed-transforms.md) | `example-mixed-coarsen` |
| [Count a trailing partial group](mixed-transforms.md) | `example-mixed-rebin` |
| [Transfer to channel-major storage](mixed-transforms.md) | `example-mixed-permutation` |
| [Merge two independent shards](mixed-transforms.md) | `example-mixed-merge` |
| [Own an exact temperature point](affine-units.md) | `example-affine-unit` |
| [Convert absolute readings](affine-units.md) | `example-affine-conversion` |
| [Subtract two survey points](affine-units.md) | `example-point-difference` |
| [Translate a survey point](affine-units.md) | `example-point-translation` |
| [Map a dateline crossing](spherical-projections.md) | `example-mercator` |
| [Recover a geographic grid](spherical-projections.md) | `example-inverse-mercator` |
| [Place a station on a polar chart](spherical-projections.md) | `example-stereographic` |
| [Invert a polar chart](spherical-projections.md) | `example-inverse-stereographic` |
| [Inspect low and detail bands](haar.md) | `example-haar-analysis` |
| [Reconstruct edited Haar bands](haar.md) | `example-haar-synthesis` |
| [Borrow a multilevel approximation](haar.md) | `example-haar-pyramid` |
| [Filter small changes](haar.md) | `example-haar-threshold` |
| [Average multiplicative growth](positive-means.md) | `example-geometric-mean` |
| [Average equal-distance speeds](positive-means.md) | `example-harmonic-mean` |
| [Annualize unequal durations](positive-means.md) | `example-weighted-geometric-mean` |
| [Average unequal-distance speeds](positive-means.md) | `example-weighted-harmonic-mean` |
| [Remove a bright speck](gray-morphology.md) | `example-gray-opening` |
| [Move by a signed binary64 count](float-steps.md) | `example-float-advance` |
| [Count representable steps exactly](float-steps.md) | `example-float-distance` |
| [Find the spacing at a magnitude](float-steps.md) | `example-float-spacing` |
| [Measure relative and epsilon differences](float-steps.md) | `example-relative-difference` |
| [Assemble a compressed vector](sparse-vector.md) | `example-sparse-vector` |
| [Subtract sparse vectors with different supports](sparse-vector.md) | `example-sparse-scaled-add` |
| [Keep the residual of a sparse dot product](sparse-vector.md) | `example-sparse-dot` |
| [Form a wide sparse outer product](sparse-vector.md) | `example-sparse-outer` |
| [Draw counts](count-sampling.md) | `example-poisson-sampler` |
| [Draw a positive amount](gamma-sampling.md) | `example-gamma-sampler` |
| [Simulate a lifetime](tail-sampling.md) | `example-weibull-sampler` |
| [Find a byte pattern](byte-regex.md) | `example-regex-search` |
| [Read an ISO timestamp](civil-time.md) | `example-iso-timestamp` |
| [Check a quantity’s dimensions](si-units.md) | `example-si-quantity` |
| [Reuse a byte buffer](block-pools.md) | `example-chunk-pool` |
| [Share identical labels](block-pools.md) | `example-flyweight` |
| [Deliver ordered events](event-signal.md) | `example-event-signal` |

<details>
<summary>Searching, sorting and statistics</summary>

[Inclusive and exclusive scans](scan.md) share the range-query monoid
policies. Run `pixi run example-scan` to turn batch lengths into offsets.
Use [lazy ranges](lazy-ranges.md) to feed a filtered transform straight
into a scan. Try `pixi run example-transformed` or `pixi run example-zip-view`.

[Stable integer sorting](integer-sort.md) handles UInt32 and Int32 keys.
Run `pixi run example-integer-sort` for a projected record example.

[RunningStats](statistics.md) tracks mean and variance in constant space.
Run `pixi run example-statistics` for a solver that summarizes every evaluation.
[Paired covariance, weighted observations, rolling variance and P²](streaming-summaries.md)
support independent SIMD lanes. Try `pixi run example-paired-stats`,
`pixi run example-weighted-stats`, `pixi run example-rolling-variance` and
`pixi run example-p-square-quantile`.

[Sorted span searches](bounds.md) return lower, upper and equal-range
offsets. Run `pixi run example-bounds` to find events by timestamp.

[Order statistics and smallest-k selection](selection.md) work in place.
Run `pixi run example-selection` for the fastest ten of a million samples.

[Sorted set operations](sorted-sets.md) preserve duplicate counts.
Run `pixi run example-sorted-sets` for postings and event reconciliation.

[Horspool byte search](horspool.md) falls back to KMP on long near misses.
Run `pixi run example-horspool` for binary and UTF-8 searches.

[Checked binary fields](endian.md) support either byte order at every
whole-byte width from 16 through 64 bits.
Run `pixi run example-endian` to update a length-prefixed record.
[Integer prefixes](integer-text.md) report where the next field begins.
Use `pixi run example-integer-parse` to read a number and
`pixi run example-integer-format` to write it into caller storage.
[Hex](hex-codec.md) turns bytes into ASCII pairs. A
[trimmed span](ascii-trim.md) borrows the original field.

[Streaming CRC](crc.md) supports incremental bytes and independent
records. Run `pixi run example-crc`. [Bulk MT19937](mt19937-bulk.md)
fills a span with the same stream as consecutive scalar draws.
Run `pixi run example-mt19937-bulk`.

[`RegularHistogram`](histogram.md) counts Float64 readings with checked
UInt64 bins, explicit flows and scalar or SIMD bulk fills. Run
`pixi run example-histogram` to convert frequencies into group offsets.

`KMPPattern[T]` and `KMPStringPattern` provide reusable compiled sequence/UTF-8
matching, including overlapping matches and explicit empty-pattern semantics.
See the [KMP contract](kmp.md); run `pixi run example-kmp`.

</details>

<details>
<summary>Queues, vectors and associative containers</summary>

`PriorityQueue[T,before]` adds custom priority ordering over stdlib `BinaryHeap`;
`BoundedQueue[T]` adds fixed-capacity, rejecting FIFO semantics over stdlib
`Deque`. Their [contracts](queue-adapters.md) explain the stdlib overlap
and storage guarantees. Use stdlib directly for ordinary max-heaps and evicting
bounded deques. Run `pixi run example-queue-adapters`.

[`CircularBuffer[T]`](circular-buffer.md) maintains a rolling history.
Append from either end to recover an evicted value, or borrow the history
as two ordered spans. Run `pixi run example-circular-buffer`.

[`StaticVector[T,N]`](static-vector.md) keeps a fixed inline capacity,
supports insertion and indexed removal, and returns a rejected value from
`try_append`. Run `pixi run example-static-vector`.

`SmallVector[T,N]` provides owning inline storage with heap spill, checked
indexing, amortized append, and move-only element support. See the
[contract](small-vector.md), or run `pixi run example-small-vector`.

`FlatSet[T]` and `FlatMap[K,V]` provide sorted owning flat collections with
O(log(n+1)) lookup and O(n+1) worst-case insertion/removal. Duplicate keys
preserve the original representative; queries return owned copies. See the
[contract and validation](flat-containers.md), and run
`pixi run example-flat-containers` or `pixi run test-flat-containers`.

`HashMap[K,V]` and `HashSet[K]` provide owning linear-probing
containers with replacement, lookup, deletion, reserve, independent copies, and
owned snapshots. Expected O(1) lookup/removal and amortized insertion require
well-distributed hashing; tombstones and adversarial worst cases are detailed
in the [contract and validation](scalar-hash-containers.md). Run
`pixi run example-hash-containers`. Choose an optional compile-time width
for [SIMD probing](hash-probing.md) with `pixi run example-hash-probing`.
[HashMultiMap](hash-multimap.md) preserves the order of every value
for a key, including duplicates. Run `pixi run example-hash-multimap`.

[`MultiIndex[Job]`](multi-index.md) owns records once, finds them by
unique ID and walks half-open priority ranges in order. Change either key
with checked replacement. Run `pixi run example-multi-index`.

[`BiMap[L,R]`](bimap.md) gives each key one partner and rejects
conflicting insertions or renames. Run
`pixi run example-bimap` to look up names and IDs.

`DAryHeap`, `BinomialHeap`, `FibonacciHeap`, `PairingHeap`, and `SkewHeap`
provide scalar owning priority queues with compile-time ordering, independent
copies, and donor-emptying merge. Node-heap arena transfer makes public merge linear in donor retained storage,
plus algorithm and growth costs. See [heap contracts](heaps.md).
Run `pixi run test-heaps` or `pixi run example-heaps`.

`IndexedPriorityQueue[T]` supports dense IDs, priority changes,
removal, and deterministic minimum extraction. See [the contract](indexed-priority-queue.md)
and run `pixi run example-indexed-priority-queue`.

</details>

<details>
<summary>Trees, ranges, bitsets and spatial queries</summary>

`ByteTrie[T]` adds uncompressed byte-keyed storage, exact lookup, erase,
lexicographic prefix enumeration and longest-prefix matching. See the
[contract](byte-trie.md), `pixi run example-byte-trie` and
`pixi run test-byte-trie`.

`RoaringBitmap` adds compressed UInt32 membership with sparse array and dense
bitmap containers, insertion/removal, union, intersection, and sorted snapshots.
See the [contract](roaring-bitmap.md) and run
`pixi run example-roaring-bitmap` or `pixi run test-roaring-bitmap`.

`LazySegmentTree[A]` supports composable range updates and ordered range queries
in O(log(n+1)); `IntAffineSum` supplies addition, assignment, and scaling.
`SparseTable[M]` provides O(1) static range queries for idempotent monoids, with
O(n log(n+1)) preprocessing/storage. See [contracts](range-queries.md),
`pixi run example-range-updates`, and `pixi run example-static-ranges`.

`BinarySearchTree[T]` provides a generic, unbalanced ordered set: insert, remove,
membership, extrema, and sorted snapshots. Queries/removal take O(h), which can
be O(n); insertion also has amortized buffer-growth costs. See its
[contract and validation](binary-search-tree.md), including a passing
Boost.Intrusive comparison. No performance comparison has been measured yet.

`SplayTree[T]` provides a self-adjusting ordered set with mutating `contains()`
queries. Accesses, insertions, and removals take amortized O(log(n+1)) time,
with O(n+1) worst cases. See its [contract and validation](splay-tree.md).
Run `pixi run test-splay-tree` or `pixi run example-splay-tree`.

`ScapegoatTree[T]` provides read-only ordered lookup with occasional subtree
rebuilding: O(log(n+1)) worst-case lookup and amortized updates, with O(n+1)
worst-case updates. See its [contract and validation](scapegoat-tree.md).
Run `pixi run test-scapegoat-tree` or `pixi run example-scapegoat-tree`.

`Treap[T]` provides an owning ordered set with deterministic seeded priorities,
read-only lookup and iterative rotations. Worst-case operations are O(n+1);
expected logarithmic tree work requires random-priority assumptions. See the
[contract and Boost validation](treap.md). Run `pixi run test-treap` or
`pixi run example-treap`.

`RedBlackTree[T]` provides the same ordered-set API with guaranteed logarithmic
height. Lookup, insertion, and removal take O(log(n+1)) assuming constant-time
key operations and single-node allocation/free. Individually allocated nodes
avoid whole-buffer growth. See its [contract and validation](red-black-tree.md).

`OrderedMap[K,V]` and `OrderedMultiSet[T]` reuse red-black balancing for
logarithmic lookup and single-element updates. Map replacement preserves the
original equivalent key; multiset stores every payload and removes equivalents
in insertion order. Bounds and sorted snapshots return copies. See their
[contracts and validation](ordered-map-multiset.md), including
output-sensitive counting and repeated-removal bounds. Run
`pixi run test-ordered-collections` or `pixi run example-ordered-collections`.

`OrderStatisticTree[T]` adds zero-based `select(k)` and lower-bound `rank(key)`
to the owning red-black ordered-set API. Queries and updates take worst-case
O(log(n+1)); storage is O(n). See its [contract and validation](order-statistic-tree.md).
Run `pixi run example-order-statistic-tree` or `pixi run test-order-statistic-tree`.

`BTree[T, t]` provides the same owning ordered-set API with compile-time minimum
degree `t >= 2`. It stores keys in internal nodes and leaves. Operations visit
O(1 + log_t(n+1)) nodes and use O(t(1 + log_t(n+1))) comparisons/shifts; allocation
and key-copy costs are accounted for separately. See its
[contract and validation](b-tree.md).

`AVLTree[T]` provides owning ordered keys, worst-case logarithmic updates,
nonmutating lookup, and lower/upper bounds. See its [contract](avl-tree.md)
and run `pixi run example-avl-tree`.

`FenwickTree[dtype]` provides fixed-size prefix sums and dense frequency tables
with signed integer arithmetic. Build, copy, reset and snapshots take O(n);
point updates and range queries take O(log(n+1)). See its
[contract and validation](fenwick-tree.md) for half-open ranges and wrapping
arithmetic semantics.

`SegmentTree[M]` provides configurable ordered range aggregates through a
compile-time monoid policy. Build, copy, reset, and storage take O(n); point
replacement and range queries take O(log(n+1)); get and whole-range aggregation
take O(1), assuming constant-cost values and policy operations. See its
[contract and validation](iterative-segment-tree.md). Run
`pixi run example-segment-tree` or `pixi run test-segment-tree`.

`DynamicBitSet` provides runtime-sized dense membership with O(1) bit access
and O(ceil(n/64)) bulk Boolean operations, shifts, and cardinality. See its
[contract and validation](dynamic-bitset.md), including a passing
Boost.DynamicBitset comparison. Run `pixi run example-dynamic-bitset` or
`pixi run test-dynamic-bitset`.

Bitset Boolean operations and cardinality now have opt-in compile-time SIMD
widths: e.g. `count[4]()` and `bit_and[4](other)`. Defaults retain scalar paths.
`intersection_count(other)` counts common bits without allocating a result.
See [the SIMD benchmark and its limits](dynamic-bitset-simd.md); build the
native driver with `pixi run benchmark-dynamic-bitset-build`.

`IntervalSet[T]` joins half-open coverage and supports union, intersection,
difference, and symmetric difference. `IntervalMap[T,P]` combines overlapping
values, splits on assignment/erasure, and joins equal neighbors; its default
policy sums integer contributions and removes zero-valued segments. Both use
a balanced tree with O(log(s+1)) point lookup and O(log(s+1) + k) mutation of a
range that meets k segments.
See [interval algebra](interval-algebra.md) and run
`pixi run example-interval-algebra`.

`IntervalOverlapTree[T]` preserves duplicate records
and supports removal by stable ID. See [the contract](interval-overlap-tree.md)
and run `pixi run example-interval-overlap-tree`.

`BallTree[D, leaf_capacity]` owns a static Float64 point snapshot and provides
nearest, k-nearest, and radius queries with stable input IDs. Its explicitly
[documented upper-distance contract](ball-tree.md) determines radius
boundaries; returned distances are outward-rounded, not correctly rounded norms.
Queries can visit every point. Compile consumers with `--fp-mode contract=off`.

`RTree[T,D,capacity=16]` owns dynamic closed boxes and generic payloads, with
stable IDs, quadratic splits, deletion, intersection and exact nearest-box
queries. Run `pixi run example-rtree-nearest` for `nearest` and `knn`. It passes
native model/invariant tests and a pinned Boost.Geometry comparison. See its
[contract and limits](r-tree.md); run `pixi run example-r-tree`.

Run the BST example alone with `pixi run example-bst` and its tests with
`pixi run test-bst`.
For the B-tree, use `pixi run example-btree`, `pixi run test-btree`, and
`pixi run test-btree-owned`.
For the balanced tree, use `pixi run example-rbtree` and `pixi run test-rbtree`.
For prefix sums, use `pixi run example-fenwick-tree` and `pixi run test-fenwick-tree`.
For spatial queries, use `pixi run example-ball-tree` and `pixi run test-ball-tree`.

</details>

<details>
<summary>Graphs and connectivity</summary>

`DisjointSet` uses union by size with iterative path compression,
O(n) storage, and O(α(n)) amortized merge/connectivity/size operations. Invalid
IDs raise errors; connectivity queries mutate storage to compress paths.

`RollbackDisjointSet` adds reversible connectivity with union by size,
read-only queries, snapshots and rollback. See [the contract](rollback-disjoint-set.md)
and run `pixi run example-rollback-dsu` or `pixi run test-rollback-dsu`.

`AdjacencyListGraph` provides fixed-vertex directed multigraph storage with
amortized O(1) insertion and nonallocating neighbor views. `CSRGraph` owns an
immutable O(V+E) snapshot that preserves outgoing insertion order. See the
[API, invariants, and validation](graph-storage.md). Run
`pixi run test-graph` or the BFS example with `pixi run example-graph`.

`breadth_first_search` returns unweighted distances and parents;
`depth_first_search` returns a complete iterative forest with discovery/finish
order and cycle detection. `topological_order` returns a deterministic DAG
ordering or raises on a cycle. All support both graph types in O(V+E+1) time
and O(V+1) output/auxiliary storage. See [contracts](graph-algorithms.md);
run `pixi run test-graph-algorithms` or `pixi run example-graph-traversal`.

Use [vertex maps](graph-layout.md) to keep application data separate
from graph storage. For a simple undirected graph, `auto_cuthill_mckee`
chooses a start per component and returns an ordering. Measure any
ordering with `graph_bandwidth` or `graph_wavefront`. Try
`pixi run example-graph-wavefront` to compare two choices on a star.

`dijkstra(V, edges, source)` computes directed shortest paths with nonnegative
Int64 weights. `kruskal(V, edges)` returns an undirected minimum spanning forest,
including disconnected graphs and negative weights. Both use `WeightedEdge`
records, return owned results, and check numeric overflow. See the
[contracts and validation](weighted-graph-algorithms.md), and run
`pixi run example-weighted-paths` or `pixi run test-weighted-graph-algorithms`.

`astar(V, edges, source, goal)` finds one checked shortest path and preserves
parallel edge IDs. Pass a consistent heuristic as a fifth argument. See the
[A* contract](astar.md) and run `pixi run example-astar`.

`bellman_ford(V, edges, source)` adds signed Int64 shortest paths and an explicit
source-reachable negative-cycle flag. Its owned result separates reachability
from distance values. See the [contract](weighted-graph-algorithms.md#bellmanford)
and run `pixi run example-bellman-ford` or `pixi run test-bellman-ford`.

`strongly_connected_components(graph)` returns component membership and a
deduplicated condensation DAG with topologically ordered IDs in O(V+E+1).
`TwoSAT(N)` accepts signed one-based literals through `add_clause(a,b)` and
returns an assignment or `None` in O(N+C+1). See the [contract](scc-two-sat.md)
and run `pixi run example-scc-two-sat` or `pixi run test-scc-two-sat`.

`max_flow(V, edges, source, sink)` computes exact Int64 maximum flow and a
minimum-cut certificate using highest-label push–relabel, and `edmonds_karp`
offers the textbook method with the same contract. Results include per-edge flows,
paired residual arcs and the source-side partition. See the
[contract](maximum-flow.md), and run `pixi run example-network-flow` or
`pixi run test-maximum-flow`.

`min_cost_flow(V, edges, source, sink, flow_limit=...)` adds minimum costs
and optional flow limits with nonnegative Int64 `CostEdge` capacities/costs.
It returns owned per-edge flows and paired residual arcs, using capacity-scaled
shortest paths with potentials and checked result arithmetic. See the
[contract](minimum-cost-flow.md), `pixi run example-minimum-cost-flow`,
and `pixi run test-minimum-cost-flow`.

`hopcroft_karp(left_count, right_count, edges)` returns maximum bipartite
matching pairs, mate arrays and a minimum vertex cover using separate dense
partition IDs. Worst-case O((V+E) sqrt(V)+1) time and O(V+E+1) storage. See the
[contract](bipartite-matching.md), `pixi run test-bipartite-matching`,
and `pixi run example-job-assignment`.

`floyd_warshall` builds all-pairs signed distance tables with separate reachability,
path reconstruction and explicit global negative-cycle behavior. See the
[contract](floyd-warshall.md); run `pixi run test-floyd-warshall` or
`pixi run example-floyd-warshall`.

`BinaryLiftingLCA` and `HeavyLightDecomposition` add validated static forest
queries. `HeavyLightTree[M]` supports ordered path/subtree aggregates and point
assignment using SegmentTree; decomposition ranges also work with FenwickTree.
See the [contract](tree-queries.md), `pixi run test-tree-queries`, and
`pixi run example-tree-paths`. `LevelAncestor` returns the kth ancestor in
O(1); see the [contract](level-ancestor.md) and `pixi run example-level-ancestor`.

</details>

<details>
<summary>Optimization and search</summary>

`cma_es` adds seeded, unconstrained full-covariance continuous minimization,
with adaptive step size, strict evaluation budgets and owned best results.
See the [contract](cma-es.md) and run `pixi run example-cma-es`.

`lbfgs` adds unconstrained gradient-based minimization with limited-memory
updates, a strong-Wolfe line search and explicit failure statuses. Supply a
value and gradient through `DifferentiableObjective`; see the
[contract](lbfgs.md) and run `pixi run example-lbfgs`.

`differential_evolution` adds seeded, bounded continuous minimization with
classical DE/rand/1/bin, a strict objective-evaluation budget, specialized
objective types, and owned results. See the [contract](differential-evolution.md)
and run `pixi run example-differential-evolution` for parameter fitting.

`bayesian_optimization` adds budgeted expensive-objective minimization using a
small dense Gaussian process, fixed kernel parameters, expected improvement,
and DE acquisition search. The GP and EI are also reusable independently. See
the [contract](bayesian-optimization.md) and run
`pixi run example-bayesian-optimization`.

`binary_genetic_algorithm` adds seeded subset optimization over DynamicBitSet
with tournament selection, crossover, mutation and elitism. See the
[contract](binary-genetic-algorithm.md) and run
`pixi run example-subset-selection`.

`simulated_annealing` adds seeded minimization over generic candidates and
user-defined neighborhoods, with geometric cooling and a strict evaluation
budget. See the [contract](simulated-annealing.md) and run
`pixi run example-simulated-annealing` for a job-permutation example.

`nsga_iii` adds scalar fixed-reference many-objective selection using the
`NSGAProblem` genome/variation interface. `nsga_iii_select` exposes survivor
indices independently. See [normalization, niching, and limits](nsga-iii.md);
run `pixi run test-nsga-iii` and `pixi run example-nsga-iii`.

`compact_genetic_algorithm` adds a scalar estimation-of-distribution minimizer
for bitsets, with an explicit seed, exact evaluation budget and an owned
probability-model snapshot. For dimension D it uses O(D+1) storage without
an explicit population. See [the contract](compact-genetic-algorithm.md); run
`pixi run test-compact-genetic-algorithm` or
`pixi run example-compact-genetic-algorithm`.

NEAT network genomes and operators are available separately from selection:
shared innovations, structural mutations, homologous crossover, compatibility
and species grouping, plus synchronous recurrent execution. See the
[NEAT contract](neat.md); `pixi run example-neat` combines genome variation
with NSGA-II. Species-based reproduction scheduling remains separate.

MAP-Elites adds a generic behavioral grid archive and seeded quality-diversity
search. It retains the best candidate in each occupied cell, supports maximizing
or minimizing fitness, and samples parents uniformly across occupied cells.
Run `pixi run example-map-elites-neat` to evolve structurally varying NEAT
networks grouped by their responses to two inputs. See the
[MAP-Elites API and bounds](map-elites.md); run `pixi run test-map-elites`
for archive, independent-model, and NEAT integration tests.

Expression-tree **genetic programming** supports symbolic regression with
seeded evolution, subtree crossover/mutation and bounded tree growth.
See the [API contract](genetic-programming.md) and run
`pixi run example-symbolic-regression` (`pixi run test-genetic-programming`
for its native tests).

`moea_d` adds scalar multiobjective optimization through Tchebycheff decomposition
and neighboring subproblems, using the same `NSGAProblem` genome/variation
interface. See [contracts and numerical limits](moea-d.md);
run `pixi run test-moea-d` and `pixi run example-moea-d`.

`monte_carlo_tree_search` adds bounded, seeded UCT for deterministic sequential
planning and two-player games, with generic state/action types and max/min turns.
See the [contract](monte-carlo-tree-search.md); run `pixi run test-mcts`
and `pixi run example-take-away` for a game-search example.

</details>
