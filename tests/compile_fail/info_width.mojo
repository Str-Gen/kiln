"""Reject unsupported INFO widths even with empty input."""
from datastructures import escape_info


def main() raises:
    print(escape_info[3](""))
