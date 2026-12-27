"""A slash inside one decoded segment stays within that segment."""
from datastructures import PathEditor


def main() raises:
    var path = PathEditor("draft/2026".as_bytes())
    path.replace(0, "id:7".as_bytes())
    path.append("north/east".as_bytes())
    print(path.encoded())
