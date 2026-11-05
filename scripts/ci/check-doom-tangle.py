#!/usr/bin/env python3
"""Fail if dotfiles/doom/config.el has drifted from config.org.

config.org is the literate source and tangles to config.el, but the tangled
file is committed as well, and it is only regenerated when someone opens and
saves config.org in Emacs (org-auto-tangle).  Edit config.org on a machine
that never opens it and config.el silently lags behind.  Doom loads config.el,
so the running editor then diverges from the file the commits describe.  This
is not theoretical: the doom-font switch to "monospace" landed in config.org
in "Drop Dux Shell; theme/font catalogs" and sat there unturned for the whole
window until an unrelated session happened to open the file in Emacs.

The second failure mode is a src block whose language has no tangle target.
Only `header-args:elisp` carries `:tangle config.el`, so a block marked
`emacs-lisp` is dropped on the floor -- real configuration that never reaches
Doom and fails silently, with nothing in any log.  The calfw, org-contacts and
valign blocks were all dead this way.

Tangling is reproduced here instead of shelling out to Emacs, which keeps this
to a plain python3 step with no store substitutions: org-babel concatenates the
matching blocks in order, separated by a blank line.  That is exact, not an
approximation -- it is checked byte-for-byte against the committed config.el.

Usage: check-doom-tangle.py [path/to/dotfiles/doom]
"""

import io
import os
import re
import sys

# Languages that are Emacs Lisp by another name.  A block in any of these is
# config the author means to run, so one that does not tangle is a bug.
ELISP_LANGS = {"elisp", "emacs-lisp"}

BEGIN_RE = re.compile(r"^\s*#\+begin_src\s+(\S+)(.*)$", re.IGNORECASE)
END_RE = re.compile(r"^\s*#\+end_src\s*$", re.IGNORECASE)
PROPERTY_RE = re.compile(
    r"^\s*#\+PROPERTY:\s*header-args:(\S+)\s+(.*)$", re.IGNORECASE
)
TANGLE_RE = re.compile(r":tangle\s+(\S+)")


def parse_org(path):
    """Return (tangle_targets, blocks) for an org file.

    tangle_targets maps language -> tangle file, from the #+PROPERTY lines.
    blocks is a list of (line_number, language, header_args, body).
    """
    with io.open(path, encoding="utf-8") as fh:
        lines = fh.readlines()

    targets = {}
    blocks = []
    lang = args = None
    body = None
    start = 0

    for num, line in enumerate(lines, 1):
        prop = PROPERTY_RE.match(line)
        if prop and body is None:
            tangle = TANGLE_RE.search(prop.group(2))
            if tangle:
                targets[prop.group(1).lower()] = tangle.group(1)
            continue

        begin = BEGIN_RE.match(line)
        if begin and body is None:
            start, lang, args, body = num, begin.group(1).lower(), begin.group(2), []
            continue

        if END_RE.match(line) and body is not None:
            blocks.append((start, lang, args, "".join(body)))
            body = None
            continue

        if body is not None:
            body.append(line)

    if body is not None:
        sys.exit("%s: unterminated #+begin_src at line %d" % (path, start))

    return targets, blocks


def main():
    doom_dir = sys.argv[1] if len(sys.argv) > 1 else "dotfiles/doom"
    org_path = os.path.join(doom_dir, "config.org")
    el_path = os.path.join(doom_dir, "config.el")

    for path in (org_path, el_path):
        if not os.path.exists(path):
            sys.exit("missing %s" % path)

    targets, blocks = parse_org(org_path)
    problems = []
    tangled = []

    for num, lang, args, body in blocks:
        per_block = TANGLE_RE.search(args or "")

        # ':tangle no' is org's own way to park a block.  Honour it: the block
        # stays out of config.el, deliberately and visibly.
        if per_block and per_block.group(1).lower() == "no":
            continue

        # Any other per-block :tangle redirects the block to a file this
        # checker does not model.  Refuse to guess rather than mislead.
        if per_block and lang in ELISP_LANGS:
            problems.append(
                "%s:%d: per-block ':tangle %s' is not modelled by this check.\n"
                "    Teach check-doom-tangle.py about it before using one."
                % (org_path, num, per_block.group(1))
            )
            continue

        if targets.get(lang) == "config.el":
            tangled.append(body)
            continue

        # An elisp block that tangles nowhere is config that silently never
        # runs -- the failure this check exists to make loud.
        if lang in ELISP_LANGS:
            problems.append(
                "%s:%d: '#+begin_src %s' has no tangle target, so this block "
                "never reaches config.el.\n"
                "    Use '#+begin_src elisp' (the language given ':tangle "
                "config.el') if it is\n"
                "    meant to run, or add ':tangle no' to park it on purpose."
                % (org_path, num, lang)
            )

    if problems:
        print("\n".join(problems), file=sys.stderr)
        sys.exit(1)

    if not tangled:
        sys.exit("%s: no blocks tangle to config.el; check the header-args "
                 "#+PROPERTY line" % org_path)

    expected = "\n\n".join(body.rstrip("\n") for body in tangled) + "\n"

    with io.open(el_path, encoding="utf-8") as fh:
        actual = fh.read()

    if expected != actual:
        print(
            "%s is out of date with respect to %s.\n"
            "Open config.org in Emacs and save it (org-auto-tangle "
            "regenerates config.el),\n"
            "or run:\n"
            "  emacs --batch -l org --eval '(org-babel-tangle-file \"%s\")'\n"
            "then commit both files together."
            % (el_path, org_path, org_path),
            file=sys.stderr,
        )
        sys.exit(1)


if __name__ == "__main__":
    main()
