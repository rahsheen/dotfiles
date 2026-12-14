#!/usr/bin/python3
"""PreToolUse(Bash) guard for two zsh traps that a written rule did not prevent.

1. `$var:x` -- zsh reads `:x` as a history modifier, also inside double quotes.
2. An unquoted glob in `--flag=*.tsx` -- zsh expands it, and with no match the
   command fails with "no matches found".

Exit 2 blocks the call and shows stderr to the agent. Exit 0 lets it run.
/usr/bin/python3 because the asdf python3 shim can fail on a Coder box.
"""
import json
import re
import sys

QUOTED_HEREDOC = re.compile(r"<<-?\s*(['\"])(\w+)\1[^\n]*\n.*?\n\s*\2\s*(?:\n|$)", re.S)
ANY_HEREDOC = re.compile(r"<<-?\s*(['\"]?)(\w+)\1[^\n]*\n.*?\n\s*\2\s*(?:\n|$)", re.S)
IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


def scan(cmd):
    """Yield (char, quote_state, index), where quote_state is None, "'" or '"'."""
    state = None
    i = 0
    while i < len(cmd):
        c = cmd[i]
        if state is None:
            if c == "\\":
                i += 2
                continue
            if c in "'\"":
                state = c
                i += 1
                continue
        elif state == "'":
            if c == "'":
                state = None
            i += 1
            continue
        elif state == '"':
            if c == "\\":
                i += 2
                continue
            if c == '"':
                state = None
                i += 1
                continue
        yield c, state, i
        i += 1


def modifier_hits(cmd):
    text = QUOTED_HEREDOC.sub("\n", cmd)
    hits = []
    for c, _state, i in scan(text):
        if c != "$":
            continue
        m = IDENT.match(text, i + 1)
        if not m:
            continue
        end = m.end()
        if end + 1 < len(text) and text[end] == ":" and text[end + 1].isalpha():
            hits.append(text[i : end + 2])
    return hits


def glob_flag_hits(cmd):
    text = ANY_HEREDOC.sub("\n", cmd)
    hits, word, globbed = [], [], False
    for c, state, _i in list(scan(text)) + [(" ", None, -1)]:
        if state is None and c in " \t\n;|&()":
            w = "".join(word)
            if globbed and w.startswith("-") and "=" in w:
                hits.append(w)
            word, globbed = [], False
            continue
        word.append(c)
        if state is None and c in "*?" and "=" in "".join(word[:-1]):
            globbed = True
    return hits


def main():
    try:
        cmd = json.load(sys.stdin).get("tool_input", {}).get("command", "")
    except (ValueError, AttributeError):
        return 0
    msgs = []
    mods = modifier_hits(cmd)
    if mods:
        msgs.append(
            "zsh reads `:x` after `$var` as a modifier, also inside double quotes: "
            + ", ".join(sorted(set(mods)))
            + ". Write `${var}:x`."
        )
    globs = glob_flag_hits(cmd)
    if globs:
        msgs.append(
            "zsh expands an unquoted glob in a flag and fails on no match: "
            + ", ".join(sorted(set(globs)))
            + ". Quote it: `--include='*.tsx'`."
        )
    if msgs:
        print("Blocked by zsh-guard. " + " ".join(msgs), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
