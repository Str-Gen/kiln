# Incremental LF filters

These adapters process arbitrary bytes in stream order. LF ends a
line and is excluded from its payload. CR, NUL and non-UTF-8 data
are ordinary bytes. A trailing LF does not generate another line.
For CR, LF and CRLF recognition with a mandatory EOF record use
[LineReader](stream-text.md#c80--lossless-line-reader). For newline
translation see [NewlineFilter](byte-streams.md).

## F241 · Pull one line

[Example](../examples/line_splitter.mojo) · [Tests](../tests/test_line_splitter.mojo)

`LineSplitter[width]()` begins at offset zero. The optional
`start=` keyword accepts any nonnegative byte offset, otherwise
raise `ByteStreamError.negative_count()`. Width defaults to one.
Use powers of two through 64 for grouped LF searches.

- `feed(chunk)` borrows the chunk, consumes through the first LF or
  end and returns the exact number accepted. Submit the unread suffix
  again after advancing. Empty input and a pending ready line consume
  zero. On absolute offset overflow raise `overflow()` without changes.
  `consumed()` returns the next absolute offset.
- `ready()` means `current()` can return a `LineView` containing
  absolute `start`, borrowed read-only `data` and `ending` (LF or EOF).
  Repeated reads refer to the same bytes. End the borrow before the
  next mutation, move or drop. Use `view.owned()` for an independent
  `LineRecord`. `advance()` discards the ready line. On an unready
  splitter, both current and advance raise `no_line()`.
- `finish()` seals the consumed prefix. Keep any ready LF line or
  offer the nonempty unfinished payload once with EOF. An empty stream
  offers nothing. Further finishes are harmless. Future feeds raise
  `closed()` even with empty input. `closed()` as a query is true
  after sealing and advancing past the last line.
- `reset()` drops storage and begins again at zero. Copies capture
  independent state and pending data, including any ready line.

The buffer holds exactly the consumed payload since the last advance.
Search only inside the supplied window and stop at its first LF.
All earlier positions tested negative, so a grouped search may
overlap its last full vector without changing the boundary. Short
windows use scalar tails. For r consumed bytes a feed takes O(r+1)
amortized time, with an additional O(b) on growth for b prior buffered
bytes. One scan can inspect up to 4 × width−1 bytes beyond the first hit
within the chunk, a constant for fixed widths. Space is O(1+longest
line). Copying or owning b bytes takes O(b+1) time and space. Other
operations, including moves and releasing a byte buffer, take O(1).

## F242 · Select lines in order

[Example](../examples/line_selector.mojo) · [Tests](../tests/test_line_selector.mojo)

`LineSelector[P, width]` takes ownership of a `LinePredicate`.
The width and byte rules match LineSplitter. Define
`accept(mut self, line: LineView[_]) -> Bool` to decide whether
to keep a line, or use `AllLines()`. The policy may maintain state.
It must return normally and finish using the view before returning.
To retain a payload, call `owned()`.

- Feed through rejected lines until a line passes or the chunk ends.
  Resume at the returned byte count. A pending match consumes zero,
  even on repeated feeds. A sealed selector raises `closed()` first.
  Require the whole offered chunk to fit the remaining absolute offset
  range, otherwise raise `overflow()` before any policy calls.
- Use `ready()`, `current()`, `advance()`, `consumed()`, `finish()`
  and `closed()` as on the splitter. Absolute offsets include rejected
  lines. Finish can present one final tail or reject it. A pending
  accepted line remains accepted across repeated finish calls.
- `selector^.take_predicate()` consumes the selector, discards unread
  state and returns its policy. Copies are available for copyable
  policies and duplicate both the buffered line and policy state.

After every call, each completed input line has received exactly one
decision in input order. A pending line has already passed, so neither
retry nor finish needs to consult the policy again. Rejection advances
immediately. Add one call per newly completed line to the splitter
bounds, including any cost of deciding on a previously buffered tail.
Policy storage and lifecycle costs are extra. Only LF search may
inspect multiple lanes at once.

## F243 · Rewrite once and drain

[Example](../examples/line_writer.mojo) · [Tests](../tests/test_line_writer.mojo)

`LineWriter[R, mode]` owns a `LineRewrite` and one reusable byte
list. Supply a nonthrowing `rewrite(mut self, line: LineView[_],
mut output: List[UInt8])` that fills an initially empty list and
retains no borrows. `CopyLine()` copies the payload as-is. Ensure
the result including any terminator fits a List. Each rewrite may
contract, expand or completely remove the payload.

- `stage(line)` borrows the line for this call and runs the policy
  once. With bytes still pending it raises `pending_output()`
  without invoking the policy or altering buffered bytes.
- Choose a `LineBreakPolicy` at compile time. The default `preserve`
  appends the supplied ending, including CR and CRLF on manually
  supplied views and no bytes for EOF. `terminate` always adds one
  LF. `suppress` adds nothing. The rule applies even to empty output.
- `pending()` is the remaining byte count. `drain(destination)`
  writes the longest prefix that fits and returns its length. It
  accepts zero capacity and leaves any unused suffix untouched.
- Copying, when the policy supports it, duplicates the staged bytes,
  cursor and policy. `writer^.take_rewrite()` returns the policy
  by move and drops any remaining output.

Only drain advances the cursor, never beyond the current staged
length. A retry therefore neither duplicates output nor repeats
effects. For a result of length b, stage costs one policy call plus
O(1) amortized for the terminator, O(1+b) if the list grows on
append. Copies cost O(1+b) plus copying the policy. Drain takes
O(1+written). Other operations take O(1) plus policy lifecycle.
Storage is O(1+maximum staged capacity) plus the policy.

## F244 · Flush a complete filter

[Example](../examples/line_filter.mojo) · [Tests](../tests/test_line_filter.mojo)

`LineFilter(predicate, rewrite)` consumes both policies. This combines
the selector and writer above. Optional parameters follow the two
policy types in the order `mode` (default preserve), `width` (one).
`LineFilter(AllLines(), CopyLine())` reproduces the input exactly.

- `feed(input, destination)` returns `StreamProgress(read, written)`
  for this call. Resume at the unread suffix. First drain pending
  output, even on empty input. Only accept more bytes while destination
  space remains. Zero capacity makes no progress. The full offered
  input must fit in the remaining absolute offset range or the call
  raises `overflow()` without changes. Feed after finish raises
  `closed()` even when no data is offered.
- `finish(destination)` seals input even at zero capacity and stages
  any accepted final tail. Return the number of bytes written. Repeat
  until `closed()` or provide a larger window. Once closed, finish
  returns zero. All writes leave the remaining destination untouched.
- `consumed()` counts all accepted input bytes. `pending()` counts
  staged output bytes, excluding any unfinished input payload.
  `filter^.take_policies()` discards both buffers and returns the
  predicate and rewrite in that order. Copies require both policies
  to be copyable and independently copy the state of both adapters.

A successful feed with nonempty input and space either consumes input
or writes a pending byte. Every selected line is staged and advanced
before accepting another byte. Thus a partial input line and pending
output never coexist. Finishing can stage a new tail without overwriting
pending data. Retry only advances the output cursor.

For fixed width, total amortized work is O(calls+input+output) plus
policy costs, including every rewrite. A single growth may also copy
the previous contents of a buffer. Storage is bounded by the two
individual buffers and policy state, independent of the total stream
length for fixed maximum line and rewrite lengths. Queries take O(1).
Copying, moving and discarding combine the two adapters' costs.

For `CopyLine` with preserved endings, when a feed begins at a line
boundary with no pending output and the entire input fits in the
destination, complete lines require no internal buffer growth.
Only the unfinished suffix needs storage. This excludes storage
inside the predicate. The predicate still observes complete lines
one at a time in input order.
