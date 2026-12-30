"""Map two external names to one composing option."""

from datastructures import OptionKind, OptionSchema


def main() raises:
    var s = OptionSchema()
    s.add("search.path", kind=OptionKind.composing)
    var pairs: List[Tuple[String, String]] = [
        ("LOCAL_DIR", "src"),
        ("OTHER", "ignored"),
        ("VENDOR_DIR", "deps"),
    ]

    def map_name(name: String) -> Optional[String]:
        if name == "LOCAL_DIR" or name == "VENDOR_DIR":
            return String("search.path")
        return None

    var parsed = s.environment(pairs, map_name=map_name)
    for i in range(len(parsed)):
        print(parsed[i].position, parsed[i].name, parsed[i].value)
