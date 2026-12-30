# Command-line and configuration options

Define one schema, parse each input independently and resolve the
sources in priority order. Files, environment variables, process
arguments and help text remain under application control. The library
accepts argument lists, configuration text and explicit environment pairs.

| Step | Example | Quick task after `pixi run --locked` |
|---|---|---|
| F093 | [Declare options](../examples/option_schema.mojo) | `test-option-schema` |
| F094 | [Read arguments](../examples/command_line.mojo) | `test-command-line` |
| F095 | [Read settings](../examples/config_options.mojo) | `test-config-options` |
| F096 | [Resolve and convert](../examples/option_values.mojo) | `test-option-values` |

## Declarations

`OptionSchema()` starts empty. `schema.add(name, short, kind=...,
required=..., default_value=...)` owns the new declaration. Omit
`short` or use an empty string for a long-only option. Names are
case sensitive. Each dot-separated component starts with an ASCII
letter and continues with ASCII letters, digits, hyphens or
underscores. An alias is a single ASCII letter. The two namespaces
are separate, so `--q` and `-q` can have different meanings.
`len(schema)` counts declarations and `schema.contains(name)`
checks the long name.

| `OptionKind` | Command-line value | Resolution |
|---|---|---|
| `value` (default) | One token or attached text | First explicit source wins |
| `flag` | No token, presence means `1` | First explicit source wins, defaults to `0` |
| `composing` | One token or attached text | Append every explicit value |

A required option cannot have a default. A flag cannot be required
or specify a different default. Even an empty string counts as an
explicit default. Invalid names, aliases or combinations and
duplicate names or aliases raise `OptionError` before any mutation.
Adding a declaration takes expected amortized time linear in the
name and storage for the name and any default.

## Arguments

`schema.command_line(args)` borrows a span of strings excluding the
program name. By default there is no abbreviation, shell processing or quote
removal. Each `OptionSource` owns its ordered occurrences. Borrow
`source[i]` to read `name`, `value` and `position`. Positions count
arguments starting at zero. A separate value uses the option's
position. By default positional arguments have an empty name.

* Use `--jobs=4`, `--jobs 4`, `-j4` or `-j 4`. Split long options
  at the first equals sign. An empty attached long value is invalid.
  An empty separate token is valid.
* In `-vqj4`, switches v and q precede option j. The first
  value-taking alias consumes all remaining bytes. For example
  `-j=4` supplies the string `=4`.
* A pending value accepts `-7` and a single `-`. A token beginning
  with `--` or a dash and an ASCII letter signals a missing value.
  Attach such a string to pass it as data.
* A standalone `-` is positional. Standalone `--` ends recognition
  and is omitted. Earlier positionals leave recognition enabled.
  Unknown names and values attached to long switches are errors.

## Configuration text

`schema.config(text)` borrows a string span. Positions count lines
starting at one. LF, CR and CRLF each terminate a line. Remove the
first `#` and all following text on each line. Trim spaces and tabs
outside a record, key and value. Split at the first `=`. Preserve
empty values, embedded equals signs, semicolons and duplicates.
Use `[ui]` or `[ui.]` followed by `font = sans` for `ui.font`.
Section and key names follow the same component rules as declarations.
A new section replaces the prior prefix. Long names alone are valid.
A flag accepts `yes`, `on`, `true`, `1` or empty text for true and
`no`, `off`, `false` or `0` for false, ignoring case.

This dialect differs from [INI](record-formats.md). In particular
the INI reader rejects duplicate keys, accepts semicolon comments
and retains inline hashes. For both option parsers the first syntax
or name failure returns a typed error with its input position and
discards temporary records.

## Resolution and typed reads

Call `schema.resolve(sources)` with the highest priority first.
The name and kind of each occurrence must match the receiving
schema. A duplicate scalar or flag in its winning source raises
`repeated(source, position)`. Skip lower-priority copies. Composing
values and `positionals` preserve source order and occurrence order.
Apply a default only in the absence of explicit entries. Then a
missing required declaration reports `required(index)` in declaration
order. All indices except configuration lines start at zero.

The owned `OptionValues` is independent of the schema and all
sources. No partial result escapes on error. Use `count(name)`
and `defaulted(name)`, which return zero and false for absent names.
`value(name, index)` borrows the selected string. `read(name,
converter, index)` applies a [field converter](field-conversion.md)
once and returns its owned value. Both default to occurrence zero
and check presence before the index. Conversion errors include
the occurrence index and original field error. Conversion is lazy.
A required string can be present yet fail a later numeric read.

## Costs

Expected parsing time is O(1+B+R) for B input bytes and tokens and
R expanded bytes and records. Expanded long names and section
prefixes count on every use. The owned source needs O(1+R) storage.
Resolution costs expected linear time in declarations, sources and
expanded input and output sizes, with storage for names, per-option
slots and accepted values. Hash collisions may make these times
quadratic. A lookup needs expected O(1+name bytes) time and temporary
space plus any conversion. Indexed access to a parsed occurrence is
constant time. Copies of owned schemas, sources and results take
linear time and space in their contents.

See the [comparison and timing notes](f-series/review-wave24.md).

## F329 · Named positional arguments

`schema.positional(name, count=1)` binds the next count positional
tokens to an existing value or composing option. A count of −1 means
all remaining positions and ends the list. An unknown name, flag,
zero, other negative count or further binding after a catch-all raises
`OptionError.invalid_declaration()` before mutation. The schema stores
one declaration index and count per binding. Even a very large count
takes O(1) space. Addition costs expected amortized O(1 + name bytes).

Without bindings, positional occurrences keep their empty names.
With bindings, named options and their arguments use no positions.
A token after `--` is always positional. After the final finite
binding, a surplus positional raises `unexpected_positional(i)`
at its zero-based argument index. Missing positions do not themselves
cause an error. Use `required=True` to require a resolved value.

Parsing advances a single binding cursor, keeping the linear bounds
above. Bound occurrences carry the declared name and kind and their
original token positions. They participate in normal repetition,
composition and precedence checks, and are omitted from
`OptionValues.positionals`. The inputs and bindings remain reusable.

## F330 · Implicit command-line values

Declare `implicit_value=String("auto")` for a scalar or composing
option. A flag already supplies its own value and rejects this
setting. A bare option still consumes the next ordinary token, even
if it is empty, the word `-`, a negative number or a candidate
positional argument. At end of input or before another option or
`--`, the bare option instead emits a copy of the implicit value.
An attached value wins. An empty attached long value is still an
error. Spelling a grouped short option consumes the rest of the
group as its value, just like any other value-taking alias.

An implicit occurrence counts as explicit for required options,
source priority and repetition. A default is used only if the
option is absent. Configuration text and positional bindings always
supply their own values. The implicit string is owned by the schema
and may itself be empty. Include the bytes copied for each expansion
in the usual parsing and storage bounds.

For example, `--level=3 --level` resolves to an error when the second
spelling supplies an implicit value. The winning source still contains
two scalar occurrences. [Boost.ProgramOptions](references.md#program-options-extensions)
can replace the first value in this case.

## F331 · Compile-time option styles

`schema.command_line[style=OptionStyle.guess](args)` selects a
spelling policy at compile time. Every style recognizes exact long
names, attached values, the `--` terminator, case-sensitive names,
implicit values and positional bindings. Disabled short spellings
become ordinary arguments. The selected policy also determines
whether the next token can supply a value. Config parsing is unchanged.

| Style | Short forms | Other long forms |
|---|---|---|
| `exact` (default) | `-q`, grouped flags and `-j4` | None |
| `guess` | Same as exact | Unique nonempty long prefix |
| `long_only` | None | None |
| `slash` | `/q`, `/j4` or `/j 4`, no clusters | None |

An exact long name wins over longer names that start with it.
Guessing raises `ambiguous_option(i)` at a second match or
`unknown_option(i)` on none. The other styles never scan declarations.
An attached value after a slash flag raises `unexpected_value(i)`.
A bare slash is ordinary text. The usual parsing bounds apply, plus
O(D × (1 + p)) worst-case time for each failed exact lookup eligible
for guessing, D the number of declarations and p the prefix byte
length. Extra scratch is constant beyond the existing key lookup.

## F332 · Typed notifications

Use `on_option(name, converter^, callback^)` to own a canonical name,
a [field converter](field-conversion.md) and a non-raising callback
of type `def(List[C.Output], Bool)`. Construction copies the name and
moves both inputs. A binding can be reused while any closure captures
are live. The callback borrows the complete converted list for one
name and receives its default status. It must not retain the borrow.

`values.notify(a, b, ...)` borrows the bindings and visits them in the
supplied order. Unknown or absent names are skipped. First convert
each present value exactly once per binding in occurrence order.
Failure raises `OptionError.notification(binding, occurrence, error)`
with zero-based indices and the underlying field error. No callback
has run. Converter effects already performed remain visible. Only
after successful preparation invoke each present binding once, in
supplied order, and return the call count. Duplicate bindings run
independently. No bindings or empty values yield zero calls.

The concrete list types are selected at compile time. Storage is
O(1 + b + n) plus converted payloads for b bindings and n matching
occurrences across them. Expected time is O(1 + b + n + name bytes)
plus conversion and callback costs, with one dictionary lookup per
binding. The resolved values remain unchanged. The application
chooses notification order independently of declaration order.

## F373 · Environment options by prefix

`schema.environment(entries, prefix)` accepts a borrowed span
of (String, String) name and value pairs. It never consults the
process environment. Supply a case-sensitive prefix, possibly
empty. Ignore names without it and the exact prefix itself.
Lowercase ASCII letters in the remaining suffix. Underscores,
dots and hyphens stay distinct. Match declared long names exactly.
A nonempty invalid or unknown suffix raises
`unknown_option(position)`. Positions count all input pairs from
zero, including ignored entries.

Preserve values verbatim, including leading and trailing spaces,
extra equals signs, empty strings and embedded NUL. Flags follow
the configuration spelling rules without trimming. An unrecognized
flag raises `invalid_flag(position)`. Repeats and encounter order
survive in the returned OptionSource. Use the normal source order
in `resolve` to choose precedence. No positional assignment or
implicit argument processing takes place.

Inputs remain unchanged. No borrow or partial output escapes.
Empty input returns an empty source. Hash lookup gives expected
O(1+B) work for B total input bytes plus pair count, assuming bounded hash-table
load and ordinary hash distribution. Include prefix length in B.
Use O(1+R) owned output for R bytes and records and O(1+L) scratch
for maximum pair length L.

## F374 · Map environment names

Call `schema.environment(entries, map_name=mapper)` to provide a
custom mapping. The callable borrows each input name as a String
and returns an owned Optional of String. None and the empty string
both skip the entry. Other results must be exact declared long
names, without prefix stripping, lowercasing or alias matching.
A callback may raise.

Visit each reached pair exactly once, in encounter order, even
for repeated or empty names. Check the mapped name and value
before the next callback. On any failure stop, retain prior
callback effects and return no partial source. There are no calls
on empty input. F373 positions, ownership, flag and source-priority
rules apply. Include returned names in its byte and scratch bounds
and add callback costs. No input or callable is retained.

## F375 · Split quoted command arguments

`split_command_line[width, quoting](text)` turns a borrowed
StringSpan into owned strings for `command_line`. Separate words
on unquoted ASCII space and tab. Other characters, including line
breaks, embedded NUL and non-ASCII whitespace, are data. There
is no shell expansion, substitution or execution. In or out of
quotes a backslash introduces a literal space, tab, single quote,
double quote or backslash. Backslash followed by n decodes a line
feed. Any other escape or trailing backslash raises
`OptionError.invalid_escape` at the backslash byte offset.

The default `CommandQuoting.paired` closes a quoted part with
the same character that opened it. The opposite quote is literal.
Concatenate adjacent parts of a word, preserve explicitly quoted
empty arguments and reject an unclosed quote at its opening byte
offset with `OptionError.unclosed_quote`. Under
`CommandQuoting.toggle`, either quote toggles the quoted state,
the end of input closes a word even in quotes and empty results
are discarded. This matches the default Boost split_unix grammar.

Empty input or only separators yields an empty list. A failure
returns no partial list. Use O(1+B) work and peak storage for B
input bytes. Width defaults to 1. Powers of two through 64 check
whole byte groups with unaligned loads, retaining the positions
of later delimiters and finishing the tail with a scalar scan.
Only ASCII syntax bytes split literal runs, so the resulting
slices preserve UTF-8 boundaries. Each syntax byte is processed
at most once and each literal run is copied in order.

## F376 · Describe registered options

Supply a keyword-only `description` when adding a declaration.
The schema owns a copy, empty by default. This does not change
matching, precedence or validation. Include the description length
in add and schema copy costs. Descriptions can be independent of
the default and implicit values, which are never printed.

`schema.help_text(width=80, column=0)` returns an owned String in
declaration order without modifying the schema. Each label begins
with two spaces. A one-letter alias appears before the bracketed
long name. Use arg for values, [arg] when implicit and no parameter
for flags. Labels stay intact even when wider than the requested
width. A nonempty description starts at a zero-based column on the
same line when the label ends earlier, otherwise on the next line.
The default column is min(24, floor(width/2)). Require width at
least two and 0 ≤ column < width. Bad layouts raise
`OptionError.invalid_layout` even for an empty schema.

Fold runs of ASCII space, tab, CR and LF within descriptions to
one space and trim the ends. Wrap before a word that would exceed
the description area. Split longer words at Unicode code point
boundaries. Continuations start at the same column. A code point
counts as one, independent of terminal rendering or graphemes.
Output uses LF after every line, with no trailing padding. Empty
schema gives an empty string. Require representable string sizes
and enough memory for the indented result. For B bytes of labels
and descriptions and R output bytes, use O(1+B+R) work and
O(1+R) result space. Allocation failure follows stdlib String.
