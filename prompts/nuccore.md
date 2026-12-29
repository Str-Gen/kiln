# Kiln on blue0 and blue1 · two batches

For a 14-hour run use [persistent mode](persistent.md) in place of the two-batch schedule.

## Paste on nuccore

> Coordinate Kiln from nuccore. Follow prompts/nuccore.md in the prepared
> worker trees. Read both worker prompts below and own both queues in this
> session. Run independent processes concurrently on blue0 and blue1.
> Keep editing the other queue during builds. Verify large components on
> nuccore as they land. Finish both batches, report evidence and stop.
> Use $mojo-syntax and the linked Mojo cheat sheets throughout.

## Worker prompts

These also work in separate sessions launched from nuccore. In that case
nuccore only schedules, reviews and verifies. Assign exactly one editor
per worktree. This run supersedes older routing and open-ended queues in
AGENTS.md and prompts/paired.md. Keep all other project checks.

### blue0

> Work only in ~/kiln-blue0 on astra/blue0 and run AMD jobs only on blue0.
> Follow prompts/nuccore.md including its Mojo and handoff rules.
> Start with test-undirected-components and test-edge-betweenness.
> Implement [wave 52](f-adapters.md#wave-52--graph-augmentation-and-clustering)
> in order. F205 adds exactly max(0,c−1) edges for c components. For F206
> validate embedding rotations and independently delete each vertex to
> check connectivity. F207 must recompute scores after each cut. F208
> needs a bounded supplied word stream and independent tree witnesses.
> Try a trait for word sources or stopping policies and test deterministic
> substitutes. Keep dependent walks scalar. Measure SIMD over independent
> label scans only where useful. Then run test-stable-partition and deliver
> [wave 53](#wave-53). Update profiling/blue0/horizon.md after each ID.

### blue1

> Work only in ~/kiln-blue1 on astra/blue1 and run AMD jobs only on blue1.
> Follow prompts/nuccore.md including its Mojo and handoff rules.
> Start with test-sparse-matrix. Deliver [wave 59](e-numerics.md#wave-59--sparse-vectors)
> in order. E233 canonicalizes pairs against one-row CSR. E234 merges scaled
> supports. E235 intersects them in documented reduction order. E236 checks
> output sizing before CSR construction. Reuse exact accumulation and
> exercise huge sparse dimensions without dense allocation. Measure SIMD
> for contiguous nonzero product runs. Then run test-fraction-float and
> deliver [wave 60](e-numerics.md#wave-60--floating-point-steps).
> E237–E240 cover signed steps, wide signed distance, spacing and relative
> error. Specify zero, infinity, NaN and overflow policies first. Test
> adjacent-value oracles across zero, subnormals and exponent boundaries.
> Specialize binary64 scalar and batched paths with compile-time widths.
> Check masked exceptional lanes and retain contract=off where required.
> Update profiling/blue1/E.md after each ID.

## Wave 53

Check existing selection, mask, stable partition and range APIs first.
Use the Boost revisions linked below under the [Boost license](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).
Compare matching semantics only. Test bounded behavior independently.

| ID | Contract | Independent verification |
|---|---|---|
| F209 | [Partition copy](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/partition_copy.hpp) into two disjoint stable outputs in one pass. | Compare tagged duplicates with two model lists. Exhaust small masks and both capacities. Check counts, untouched suffixes and predicate calls. |
| F210 | [Copy if](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/copy_if.hpp) to a bounded span without storing rejects. | Compare with native filter and a loop. Cover empty, all, none, alternating and short outputs. Measure SIMD mask selection for pure numeric predicates. |
| F211 | [Consume via callback](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/function_output_iterator.hpp) in source order using a stateful sink. | Verify exact traces, captured state, early failure and absence of later calls. Exercise the same sink with selection. |
| F212 | [Indirect reads](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/indirected.hpp) through borrowed owners without materializing values. | Compare with direct dereferences. Cover empty, repeated and reordered owners, noncopyable values and rejection of an escaping borrow in a compile probe. |

For bounded copies define the consumed prefix and written counts. Never
write beyond capacity. Document whether a rejected attempt evaluated the
predicate and test resumption. Target linear work and constant auxiliary
storage for streaming operations. Preserve scalar callback order.

## Mojo and acceptance

Read AGENTS.md, [shared](shared.md), docs/roadmap.md, docs/references.md,
the relevant wave and pinned stdlib. Use $mojo-syntax from
~/.agents/skills/mojo-syntax/SKILL.md and the [cheat sheets](https://mojolang.org/docs/reference/cheat-sheets/).
Consult [traits](https://mojolang.org/docs/reference/cheat-sheets/traits.md)
and [ownership](https://mojolang.org/docs/reference/cheat-sheets/ownership.md)
for associated types, conditional conformances and origins. Use narrow
trait compositions when multiple implementations benefit. Tie views to
their owners. Use [compile-time](https://mojolang.org/docs/reference/cheat-sheets/compile-time.md)
parameters, assertions and branches to eliminate policy dispatch and
generate test matrices. Check [SIMD types](https://mojolang.org/docs/reference/cheat-sheets/types-and-literals.md)
and conversions. Compile each specialization on locked Mojo 1.3.0.
Keep the pin and lock unchanged. Review against the skill's idiomatic
checklist and linked style guide.

For every ID write an example, contract, complexity argument and failing
native model tests first. Implement scalar Mojo, compare overlapping
stdlib and pinned Boost behavior, then benchmark justified specializations.
Check width one, native width, offset spans, empty inputs and lengths
around lane boundaries. Record throughput, memory, compile cost and
regressions on identical inputs. Keep the simpler path if gains disappear.
Wire durable tests into the default suite. Review staged diffs and commit
locally by ID. Keep shared manifest and export edits isolated.

## Coordination and verification

1. Inspect both branches, status, tips, checkpoints and live jobs. Preserve
   unrelated work. On nuccore read ~/slices/README.md and use ./s whoami
   there. If expired, notify the user immediately for ./s login and keep
   preparing local work. Once authenticated use ./s ls and ./s status
   for each worker. Confirm physical host, UTC lease end, SSH identity,
   load, free memory and compiler before staging private snapshots.
   Use the helper's connection details. Never assume short names resolve.
   Keep credentials outside Git. No lease changes, pushes or main edits.
2. Run batch 1 (F205–F208 and E233–E236) concurrently. Each worker can
   proceed to batch 2 (F209–F212 and E237–E240) after its own first wave
   while review runs. Use available cores for independent builds within
   memory limits. Serialize timings per physical host. Keep jobs and
   caches separate. Copy logs back before expiry.
3. At each public module, representation or kernel change and at least
   every four IDs, hand nuccore a frozen commit and tree hash, lock hash,
   changed tasks, AMD logs and exit statuses. Run focused tests, affected
   examples and package consumer on that exact tree on Intel immediately.
   Serialize Intel runs with flock "$HOME/.kiln-cpu.lock". Record CPU,
   flags, UTC, commands, counts and outstanding checks under profiling/.
4. At each wave run locked formatting checks, test, build, affected
   examples, maintained drivers and clean package imports on AMD and
   nuccore. For each batch combine its two exact tips in a disposable
   integration worktree on nuccore. Inspect conflicts, task registration
   and exports, then repeat the full locked suite on the combined tree.
   Preserve both worker branches. Return failures to their owner and
   retest changed snapshots. Track missing AMD runs as pending through
   outages. Report both batch identities, platform results, log paths
   and unresolved issues. Stop before E241 or F213.
