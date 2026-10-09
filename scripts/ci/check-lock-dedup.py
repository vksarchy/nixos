#!/usr/bin/env python3
"""Fail if flake.lock holds more than one nixpkgs or home-manager tree.

A new input that forgets `inputs.nixpkgs.follows` silently adds a second
nixpkgs: another tree to fetch and evaluate, and a parallel closure in the
store.  It costs disk and rebuild time without ever failing a build, so
nothing catches it by hand.  See the "collapse the duplicate nixpkgs"
commit for the cleanup this guards.

Usage: check-lock-dedup.py [path/to/flake.lock]
"""

import collections
import json
import sys

# repo identity -> how many distinct nodes are tolerated
LIMITS = {
    ("nixos", "nixpkgs"): 1,
    ("nix-community", "home-manager"): 1,
}


def main() -> int:
    path = sys.argv[1] if len(sys.argv) > 1 else "flake.lock"
    with open(path) as fh:
        lock = json.load(fh)
    nodes = lock["nodes"]
    root = lock.get("root", "root")

    # Group nodes by the repo they lock, not by node name: names are
    # arbitrary ("nixpkgs", "nixpkgs_2", "nixpkgs-unstable"), so counting
    # names would miss a duplicate that arrived under a different one.
    seen = collections.defaultdict(list)
    for name, node in nodes.items():
        locked = node.get("locked", {})
        owner, repo = locked.get("owner"), locked.get("repo")
        if owner is None or repo is None:
            continue
        seen[(owner.lower(), repo.lower())].append((name, locked.get("rev", "?")))

    failed = False
    for key, limit in LIMITS.items():
        found = sorted(seen.get(key, []))
        owner, repo = key
        if len(found) > limit:
            failed = True
            print(f"FAIL {owner}/{repo}: {len(found)} trees in the lock, expected {limit}")
            for name, rev in found:
                print(f"       {name:24s} {rev}")
            print(f"     -> give the offending input `inputs.{repo}.follows` in flake.nix,")
            print("        then re-run `nix flake lock`.")
        else:
            got = found[0][0] if found else "(absent)"
            print(f"ok   {owner}/{repo}: {len(found)} tree ({got})")

    if failed:
        duplicated = {n for key in LIMITS for n, _ in seen.get(key, [])}
        print("\nWho pulls in the extra tree:")
        for name, node in sorted(nodes.items()):
            # The root node's own inputs are the legitimate ones -- it is
            # every *other* node still pointing at a real node instead of a
            # `follows` that adds the duplicate.
            if name == root:
                continue
            for input_name, target in (node.get("inputs") or {}).items():
                # A string target is a real node; a list is a `follows`
                # redirect, which is what we want everything to be.
                if isinstance(target, str) and target in duplicated:
                    print(f"  {name}.{input_name} -> {target}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
