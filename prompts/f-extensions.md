# Kiln F121–F168 · Blue0 roadmap

The [previous queue](f-next.md) reached F120. The
[package index](../docs/roadmap.md#blue0-after-horizon) links to the
completed groups. These rows are plans until accompanied by a review.

## Priorities

The December 27, 2026 review checked local Boost headers, public
exports through F120 and E144, the next arithmetic and numerical
assignments on blue1 and the pinned Mojo standard library. The
references use the [inspected Boost tree](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
and [Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).

1. Build on existing UTF-8, numeric conversion, byte range and
   text search code. Prioritize operations on ordinary strings and
   buffers that need no ambient process state or locale.
2. Extend storage where caller-owned hooks, indirect ownership or
   alignment give a distinct lifetime guarantee. Reuse the existing
   vectors, slot arena, pointers and standard origins where suitable.
3. Reuse callback and guard patterns for cleanup and state changes.
   Document what can fail and which effects remain visible.
4. Give archive readers explicit bounds. Validate concurrency both
   through sequential models and real workers before offering a
   public handoff primitive. State exact hardware and memory ordering.
5. Extend graph metrics with a reusable quality objective, test each
   update independently and measure the complete optimizer.

Follow the [shared agreement](shared.md) and [paired workflow](paired.md).
Write a public example and failing durable checks for each new operation.
Use focused tests while iterating and verify frozen groups from the
package. Match the precise Boost subset and compare with the standard
library when available. Resolve overlap by selecting a distinct
operation. Reassess after four rows and inspect local Boost again
after F168.

## Wave 31 · Lexical paths

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F121 | Decompose POSIX paths into components, parent, filename, stem and extension. | Test repeated separators, trailing slash, root, dot files and UTF-8. | [filesystem/path](https://github.com/boostorg/filesystem/blob/3caed883713842f40299884e2940b61ee4f7b393/include/boost/filesystem/path.hpp) |
| F122 | Join paths and replace filenames and extensions. | Use absolute and relative right operands, empty replacements and multi-dot names. | [filesystem/path](https://github.com/boostorg/filesystem/blob/3caed883713842f40299884e2940b61ee4f7b393/include/boost/filesystem/path.hpp) |
| F123 | Normalize dot and parent components without filesystem access. | Check idempotence, uncancelled parents, root boundaries and trailing directories. | [filesystem/path](https://github.com/boostorg/filesystem/blob/3caed883713842f40299884e2940b61ee4f7b393/include/boost/filesystem/path.hpp) |
| F124 | Derive relative and proximate paths from a base. | Exercise disjoint roots, equal paths, parent components and reconstruction. | [filesystem/path](https://github.com/boostorg/filesystem/blob/3caed883713842f40299884e2940b61ee4f7b393/include/boost/filesystem/path.hpp) |

## Wave 32 · Composing parsers

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F125 | Recognize byte literals, ranges and classes with explicit prefix and full matches. | Compare plain byte checks on empty, offset and non-ASCII input. | [parser/parser](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/parser.hpp) |
| F126 | Compose required sequences with transactional cursor movement. | Check a failed second operand restores the original position. | [parser/parser](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/parser.hpp) |
| F127 | Choose the first successful alternative with a defined failure position. | Test shared prefixes, ambiguous choices and ties in diagnostics. | [parser/parser](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/parser.hpp) |
| F128 | Repeat a parser over a bounded or unbounded count range. | Prove progress on empty matches and test bounds, malformed counts and nested parsers. | [parser/parser](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/parser.hpp) |

## Wave 33 · Scanning and rewriting

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F129 | Search for a grammar match and report byte offsets. | Compare exhaustive starts and empty matches at both ends. | [parser/search](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/search.hpp) |
| F130 | Split a byte sequence on parser-defined separators. | Specify empty fields, trailing separators and no-match behavior. | [parser/split](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/split.hpp) |
| F131 | Replace disjoint grammar matches with fixed data. | Check overlap, replacement expansion and embedded zero bytes. | [parser/replace](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/replace.hpp) |
| F132 | Generate a different replacement for each matched range. | Check call order, callback errors and forward progress. | [parser/transform_replace](https://github.com/boostorg/parser/blob/b0d95375ffbc04b16d06988a9677eed8ce2670a2/include/boost/parser/transform_replace.hpp) |

## Wave 34 · Formatted output

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F133 | Prepare reusable positional format strings with escaped percent signs. | Validate argument counts, repeats, invalid indices and malformed escapes. | [format/format_class](https://github.com/boostorg/format/blob/66075102416bc5d0f8e0bd151a19013dadbf94ce/include/boost/format/format_class.hpp) |
| F134 | Render typed integer fields with explicit radix, sign, width and padding. | Test signed minima, zero, sign position and large widths. | [format/parsing](https://github.com/boostorg/format/blob/66075102416bc5d0f8e0bd151a19013dadbf94ce/include/boost/format/parsing.hpp) |
| F135 | Quote and decode escaped string fields. | Check both delimiters and escape characters, embedded separators and malformed suffixes. | [io/quoted](https://github.com/boostorg/io/blob/5c738076aa9aafc7392b2004c6b6f268b076a9f0/include/boost/io/quoted.hpp) |
| F136 | Join values through a caller-supplied writer and delimiter. | Compare iterator output including empty streams and formatted types. | [io/ostream_joiner](https://github.com/boostorg/io/blob/5c738076aa9aafc7392b2004c6b6f268b076a9f0/include/boost/io/ostream_joiner.hpp) |

## Wave 35 · Intrusive links

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F137 | Attach doubly-linked hooks to caller-owned records. | Check unlinked states, repeated insertion, order and tail removal. | [intrusive/list_hook](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/list_hook.hpp) |
| F138 | Splice a run between lists without copying payloads. | Compare a vector model, empty moves, overlaps and owner checks. | [intrusive/list](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/list.hpp) |
| F139 | Support a second independent hook on the same records. | Relink one index and verify the other remains unchanged. | [intrusive/list_hook](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/list_hook.hpp) |
| F140 | Maintain a singly-linked queue with caller-owned hooks. | Exercise unlink-after, head and tail transitions and bulk detachment. | [intrusive/slist](https://github.com/boostorg/intrusive/blob/de5924929620f34073ff21abe1ca0f84ba3bdb54/include/boost/intrusive/slist.hpp) |

## Wave 36 · Indirect ownership

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F141 | Own individually allocated movable values through an indexed sequence. | Verify storage addresses, destruction and ownership extraction. Compare StableVector. | [ptr_container/ptr_vector](https://github.com/boostorg/ptr_container/blob/43d147a4bd1c05a0e669698e2f6137e94eccfe32/include/boost/ptr_container/ptr_vector.hpp) |
| F142 | Transfer ranges between owning sequences. | Check identity, order, invalid ranges, source cleanup and boundaries. | [ptr_container/ptr_sequence_adapter](https://github.com/boostorg/ptr_container/blob/43d147a4bd1c05a0e669698e2f6137e94eccfe32/include/boost/ptr_container/ptr_sequence_adapter.hpp) |
| F143 | Deep-copy a collection through a caller-supplied cloning policy. | Use move-only payloads and a failing clone to check cleanup. | [ptr_container/clone_allocator](https://github.com/boostorg/ptr_container/blob/43d147a4bd1c05a0e669698e2f6137e94eccfe32/include/boost/ptr_container/clone_allocator.hpp) |
| F144 | Replace and extract individually owned values by sorted keys. | Test duplicate keys, absence and lifetime across replacement. | [ptr_container/ptr_map](https://github.com/boostorg/ptr_container/blob/43d147a4bd1c05a0e669698e2f6137e94eccfe32/include/boost/ptr_container/ptr_map.hpp) |

## Wave 37 · Aligned storage

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F145 | Compute checked upward and downward alignment and padding. | Enumerate powers of two, nonpowers, boundaries and overflowing offsets. | [align/align_up](https://github.com/boostorg/align/blob/440281d63d1c0b7c7fde63ded67b4860b57d5756/include/boost/align/align_up.hpp) |
| F146 | Carve aligned subspans out of caller-owned buffers. | Compare actual addresses on offset inputs, including insufficient space. | [align/align](https://github.com/boostorg/align/blob/440281d63d1c0b7c7fde63ded67b4860b57d5756/include/boost/align/align.hpp) |
| F147 | Own a contiguous aligned buffer for typed values. | Check byte bounds, initialization, moves, empty buffers and destruction. | [align/aligned_alloc](https://github.com/boostorg/align/blob/440281d63d1c0b7c7fde63ded67b4860b57d5756/include/boost/align/aligned_alloc.hpp) |
| F148 | Allocate successive aligned records from a bounded arena. | Check mixed alignments, rollback, exhaustion and aliases. | [align/is_aligned](https://github.com/boostorg/align/blob/440281d63d1c0b7c7fde63ded67b4860b57d5756/include/boost/align/is_aligned.hpp) |

## Wave 38 · Scoped resource management

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F149 | Run a cleanup action at scope exit, with explicit disarming. | Test normal and exceptional exit, moves and exactly-once calls. | [scope/scope_exit](https://github.com/boostorg/scope/blob/ff93702e3cd823caee81e74798e6cbe0929462d7/include/boost/scope/scope_exit.hpp) |
| F150 | Run a success-only action. | Distinguish successful completion, early return and an exception. | [scope/scope_success](https://github.com/boostorg/scope/blob/ff93702e3cd823caee81e74798e6cbe0929462d7/include/boost/scope/scope_success.hpp) |
| F151 | Roll back on failure. | Check nested failures, disarming and propagation of the original error. | [scope/scope_fail](https://github.com/boostorg/scope/blob/ff93702e3cd823caee81e74798e6cbe0929462d7/include/boost/scope/scope_fail.hpp) |
| F152 | Manage one movable resource under a typed release policy. | Verify transfer, release, invalid resource values and reset order. | [scope/unique_resource](https://github.com/boostorg/scope/blob/ff93702e3cd823caee81e74798e6cbe0929462d7/include/boost/scope/unique_resource.hpp) |

## Wave 39 · State machines

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F153 | Dispatch events through checked state transitions and state actions. | Compare explicit state tables and ordered entry and exit traces. | [statechart/state_machine](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/state_machine.hpp) |
| F154 | Select guarded transitions and handle unmatched events. | Check precedence, rejection and callback failures. | [statechart/custom_reaction](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/custom_reaction.hpp) |
| F155 | Enter child states and restore shallow history. | Trace nested departures, initial entry and reentry. | [statechart/shallow_history](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/shallow_history.hpp) |
| F156 | Defer selected events until a transition and replay in order. | Test bounded queues, repeated deferral and progress limits. | [statechart/deferral](https://github.com/boostorg/statechart/blob/076a10a15f6b60ba7ca994296c3f1efb3c423b45/include/boost/statechart/deferral.hpp) |

## Wave 40 · Value archives

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F157 | Serialize fixed scalar records through explicit archive policies. | Use checked byte offsets, exact byte fixtures and independent readers. | [archive/basic_binary_oprimitive](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/archive/basic_binary_oprimitive.hpp) |
| F158 | Read typed records with checked lengths and version metadata. | Reject truncation, wrong versions and impossible counts before allocation. | [serialization/version](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/serialization/version.hpp) |
| F159 | Encode and decode counted collections. | Check empty and nested sequences, order and partial cleanup. | [serialization/vector](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/serialization/vector.hpp) |
| F160 | Archive optional fields and absent values. | Validate presence tags and reject partial payloads. Distinguish the wire contract from Boost archive framing. | [serialization/optional](https://github.com/boostorg/serialization/blob/6134eca78b7512466f670699cbf10dfd05bfca4b/include/boost/serialization/optional.hpp) |

## Wave 41 · Bounded handoff

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F161 | Publish and consume items in a fixed single-producer single-consumer ring. | Prove publication order. Compare a sequential queue and stress separate producer and consumer workers. | [lockfree/spsc_queue](https://github.com/boostorg/lockfree/blob/d0172a27422e0c6359ab9fbcd7942aa9ba724103/include/boost/lockfree/spsc_queue.hpp) |
| F162 | Transfer batches through the ring across wraparound. | Check prefix counts, full and empty cases and tails on real workers. | [lockfree/spsc_queue](https://github.com/boostorg/lockfree/blob/d0172a27422e0c6359ab9fbcd7942aa9ba724103/include/boost/lockfree/spsc_queue.hpp) |
| F163 | Publish a latest-value snapshot to one reader. | Check monotonic observations, skipped updates and untorn payloads. | [lockfree/spsc_value](https://github.com/boostorg/lockfree/blob/d0172a27422e0c6359ab9fbcd7942aa9ba724103/include/boost/lockfree/spsc_value.hpp) |
| F164 | Provide a checked atomic update loop for a bounded counter. | Verify retry semantics, saturation and unique successful reservations under contention. | [atomic/atomic](https://github.com/boostorg/atomic/blob/8903e3ab03ab2f08c287608f204770f70cd1d6e9/include/boost/atomic/atomic.hpp) |

## Wave 42 · Graph communities

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F165 | Score weighted communities using modularity. | Compare sums over ordered vertex pairs including loops and disconnected vertices. | [graph/louvain_quality_functions](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/louvain_quality_functions.hpp) |
| F166 | Compute quality changes for single-vertex moves. | Recompute the full score before and after each trial. | [graph/louvain_quality_functions](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/louvain_quality_functions.hpp) |
| F167 | Contract communities and aggregate internal weights. | Check total weight, preserved quality and mapping back to the original graph. | [graph/louvain_clustering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/louvain_clustering.hpp) |
| F168 | Optimize communities by deterministic multilevel local moves. | Check monotone quality, finite pass limits and ties. Compare scores separately from labels. | [graph/louvain_clustering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/louvain_clustering.hpp) |
