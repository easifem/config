#!/usr/bin/env bash
# Split Fortran USE ... ONLY lists without changing identifier spelling/case.
# Requires Python 3. Default: preview a diff. Use --write to edit files.
set -euo pipefail

read -r -d '' python_code <<'PY' || :
import argparse
import difflib
from pathlib import Path
import re
import sys


def separate_comment(line):
    quote = None
    index = 0
    while index < len(line):
        char = line[index]
        if quote:
            if char == quote:
                if index + 1 < len(line) and line[index + 1] == quote:
                    index += 2
                    continue
                quote = None
        elif char in ("\"", "'"):
            quote = char
        elif char == "!":
            return line[:index], line[index:]
        index += 1
    return line, ""


def imports(text):
    items = []
    depth = 0
    start = 0
    for index, char in enumerate(text):
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
            if depth < 0:
                raise ValueError("unbalanced parentheses")
        elif char == "," and depth == 0:
            items.append(text[start:index].strip())
            start = index + 1
    items.append(text[start:].strip())
    if depth or not all(items):
        raise ValueError("incomplete ONLY list")
    return items


def convert(text, label):
    lines = text.splitlines(keepends=True)
    output = []
    index = 0
    while index < len(lines):
        first = index
        if not re.match(r"^[ \t]*use\b", lines[index], re.IGNORECASE):
            output.append(lines[index])
            index += 1
            continue

        chunks = []
        comments = []
        blocked = False
        while index < len(lines):
            raw = lines[index].rstrip("\r\n")
            code, comment = separate_comment(raw)
            # Do not join across conditional compilation boundaries.
            if raw.lstrip().startswith("#"):
                blocked = True
                break
            index += 1
            if comment:
                comments.append(comment)
            stripped = code.strip()
            if not stripped:
                # Comments and blank lines may occur inside a continuation.
                continue
            if chunks:
                stripped = stripped.lstrip("&").lstrip()
            continued = stripped.endswith("&")
            chunks.append(stripped[:-1].rstrip() if continued else stripped)
            if not continued:
                break
        else:
            blocked = True

        original = "".join(lines[first:index])
        statement = " ".join(chunks)
        match = re.match(
            r"^(use\b.*?)\b(only\s*:)\s*(.*)$", statement, re.IGNORECASE
        )
        if blocked or ";" in statement:
            if match:
                print(
                    f"{label}:{first + 1}: skipped conditional, incomplete, "
                    "or semicolon-separated USE statement",
                    file=sys.stderr,
                )
            output.append(original)
            continue
        if not match:
            output.append(original)
            continue
        try:
            items = imports(match[3])
        except ValueError as error:
            print(f"{label}:{first + 1}: skipped: {error}", file=sys.stderr)
            output.append(original)
            continue
        if len(items) == 1:
            output.append(original)
            continue

        indent = re.match(r"[ \t]*", lines[first])[0]
        newline = "\r\n" if lines[first].endswith("\r\n") else "\n"
        prefix = indent + match[1] + match[2] + " "
        # Keep every comment, before the expanded import group. This avoids
        # attaching a continuation comment to the wrong imported name.
        expanded = [indent + comment for comment in comments]
        expanded.extend(prefix + item for item in items)
        replacement = newline.join(expanded)
        if lines[index - 1].endswith(("\n", "\r")):
            replacement += newline
        output.append(replacement)
    return "".join(output)


def main():
    parser = argparse.ArgumentParser(
        prog="split-use-only.sh",
        description="Split Fortran USE ... ONLY lists into one import per line.",
        epilog=(
            "Identifier case, spelling, renames, indentation, and line endings "
            "are preserved. Comments move before the expanded import group. "
            "Conditional continuations and semicolon statements are left "
            "unchanged with a diagnostic. Commented-out USE lines are untouched. "
            "Examples: %(prog)s src/modules/Line; "
            "%(prog)s --write file.F90; cat file.F90 | %(prog)s -"
        ),
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--write", action="store_true", help="edit files in place")
    mode.add_argument(
        "--check", action="store_true", help="preview and exit 1 if changes needed"
    )
    parser.add_argument(
        "paths", nargs="+", metavar="FILE_OR_DIR",
        help="files/directories to process; - transforms stdin to stdout",
    )
    args = parser.parse_args()
    if "-" in args.paths:
        if args.paths != ["-"] or args.write or args.check:
            parser.error("stdin (-) must be used alone, without --write/--check")
        # Binary I/O preserves CRLF input even on platforms with text translation.
        text = sys.stdin.buffer.read().decode("utf-8")
        sys.stdout.buffer.write(convert(text, "<stdin>").encode("utf-8"))
        return 0

    files = set()
    for value in args.paths:
        path = Path(value)
        if path.is_symlink():
            parser.error(f"symbolic links are not processed: {path}")
        if path.is_dir():
            files.update(
                p for p in path.rglob("*")
                if p.is_file() and not p.is_symlink()
                and p.suffix.lower() in (".f90", ".f95", ".f03", ".f08", ".f18")
            )
        elif path.is_file():
            files.add(path)
        else:
            parser.error(f"path does not exist: {path}")

    changes = []
    for path in sorted(files):
        before = path.read_bytes().decode("utf-8")
        after = convert(before, str(path))
        if before != after:
            changes.append((path, before, after))
    for path, before, after in changes:
        if args.write:
            path.write_bytes(after.encode("utf-8"))
            print(path)
        else:
            sys.stdout.writelines(difflib.unified_diff(
                before.splitlines(keepends=True), after.splitlines(keepends=True),
                fromfile=str(path), tofile=str(path) + " (split imports)",
            ))
    return 1 if args.check and changes else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, UnicodeError) as error:
        print(f"error: {error}", file=sys.stderr)
        sys.exit(2)
PY

exec python3 -c "$python_code" "$@"
