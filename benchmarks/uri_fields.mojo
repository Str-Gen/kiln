"""Time fresh parsing, field replacements, serialization and port removal."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import URIEditor
from value_timing import header, measure


def _case[w: Int](n: Int) raises:
    var name = String("a") * n
    var digits = String("x") + String("7") * n
    var port = digits.as_bytes()[1:]
    var text = name.as_bytes()
    var total = (
        String("x://")
        + name
        + ":"
        + name
        + "@"
        + name
        + ":"
        + digits[byte=1:]
        + "/a?q#f"
    )
    var initial = String("x://u:p@h:0/a?q#f")
    var with_port = URIEditor[w](initial.as_bytes())
    var host = String("x://u:p@") + name + "/a?q#f"
    var cycle = URIEditor[w](host.as_bytes())
    var reps = max(2, 4096 // n)

    def parse() raises {total} -> UInt64:
        var uri = URIEditor[w](total.as_bytes())
        keep(uri)
        return UInt64(len(uri))

    def number() raises {mut with_port, port} -> UInt64:
        with_port.set_port(port)
        keep(with_port)
        return UInt64(len(with_port))

    def build() raises {text, port} -> UInt64:
        var uri = URIEditor[w]("x:/a?q#f".as_bytes())
        uri.set_encoded_user(text)
        uri.set_encoded_password(text)
        uri.set_encoded_host(text)
        uri.set_port(port)
        var s = uri.encoded()
        keep(s)
        var bytes = s.as_bytes()
        return (
            UInt64(len(bytes))
            + UInt64(bytes[len(bytes) // 2])
            + UInt64(bytes[len(bytes) - 1])
        )

    def toggle() raises {mut cycle, port} -> UInt64:
        cycle.set_port(port)
        keep(cycle)
        var result = UInt64(len(cycle))
        cycle.remove_port()
        keep(cycle)
        return result + UInt64(len(cycle))

    assert_equal(URIEditor[w](total.as_bytes()).encoded(), total)
    _ = number()
    _ = toggle()
    assert_equal(
        with_port.encoded(), String("x://u:p@h:") + digits[byte=1:] + "/a?q#f"
    )
    assert_equal(cycle.encoded(), host)
    var bytes = total.as_bytes()
    assert_equal(
        build(),
        UInt64(len(bytes))
        + UInt64(bytes[len(bytes) // 2])
        + UInt64(bytes[len(bytes) - 1]),
    )
    for sample in range(-2, 7):
        measure(0, n, w, sample, parse, repetitions=reps)
        measure(4, n, w, sample, number, repetitions=reps)
        measure(5, n, w, sample, build, repetitions=reps)
        measure(6, n, w, sample, toggle, repetitions=reps)

    # The other field validators are width-independent.
    comptime if w == 1:
        var a = URIEditor(initial.as_bytes())
        var b = URIEditor(initial.as_bytes())
        var c = URIEditor(initial.as_bytes())

        def user() raises {mut a, text} -> UInt64:
            a.set_encoded_user(text)
            keep(a)
            return UInt64(len(a))

        def password() raises {mut b, text} -> UInt64:
            b.set_encoded_password(text)
            keep(b)
            return UInt64(len(b))

        def hostname() raises {mut c, text} -> UInt64:
            c.set_encoded_host(text)
            keep(c)
            return UInt64(len(c))

        _ = user()
        _ = password()
        _ = hostname()
        assert_equal(a.encoded(), String("x://") + name + ":p@h:0/a?q#f")
        assert_equal(b.encoded(), String("x://u:") + name + "@h:0/a?q#f")
        assert_equal(c.encoded(), String("x://u:p@") + name + ":0/a?q#f")
        for sample in range(-2, 7):
            measure(1, n, w, sample, user, repetitions=reps)
            measure(2, n, w, sample, password, repetitions=reps)
            measure(3, n, w, sample, hostname, repetitions=reps)


def main() raises:
    header()
    for n in [3, 5, 17, 65, 1027, 16387]:
        comptime for w in [1, 8, 16, 32, 64]:
            _case[w](n)
