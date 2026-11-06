# mkAppModule: a module-returning function

Notes from converting `modules/torrent.nix` (audit item 27) to a shared helper.
The point of the exercise is one idea: **a NixOS module is just a value, so a
function can return one.**

## Read this first

### You only need half of this

There are two separate skills in this document, and converting the remaining
six files needs only one of them:

- **Writing the factory** is fiddly: two nested lambdas, dynamic attribute
  paths, and a `functionArgs` gotcha that cost a failed eval to find.
- **Using the factory** is filling in a table: nine lines of boilerplate and
  one line per app.

The hard half is already written and verified. A call site is just data —
`name`, `description`, and one row per app — so `creative.nix` and the rest can
be done without reading `lib/mkAppModule.nix` at all. If a row is wrong, the
error names the attribute and the line.

So the open question is not "can I learn this before continuing", it is "do I
want to understand the thing I am calling". A much less urgent question.

### Why it looks harder than it is

You already write a function that returns a module. Every time:

```nix
{ config, lib, pkgs, ... }:          # a function
{ options = ...; config = ...; }     # returning an attrset
```

That is roughly 30 files in this repo. There is no separate category called
"module" — the module system takes a function, calls it with `config`, `lib`
and `pkgs`, and merges whatever attrset comes back. `imports = [ ../torrent.nix ]`
never cared whether that function was handwritten or produced by another
function.

`mkAppModule` adds one parameter layer *in front of the thing you already
write*:

```
{ name, description, apps }:          <- new: runs once, at import
{ config, lib, pkgs, inputs, ... }:   <- the ordinary module, written 30 times already
{ options = ...; config = ...; }
```

One reading rule follows, and it is the only one needed: **read bottom-up, the
last lambda is the module.** Everything above it is arguments bound earlier.
The stack of three `}:` lines is what makes the file look difficult; the
concepts underneath are ones already in daily use here (`mkEnableOption`,
`mkIf`, `//`, `mapAttrs`).

### What is actually worth retaining, ranked

1. **"A module is a value."** The real payoff, and it reaches well past this
   refactor: it is why `imports` accepts functions, why `mkIf` and `mkMerge`
   work as they do, why `nixosSystem` is just `evalModules` with arguments, and
   how home-manager and flake-parts are built at all.
2. **"Option declarations are data."**
   `{ enable = ...; } // mapAttrs mkOpt rows` is reusable anywhere there are N
   similar toggles.
3. **The `pkgs`-is-not-in-`...` gotcha** (section 6 below). Rare, but it costs
   an hour when met cold, and it is already paid for here.
4. **Module factories specifically.** Niche — maybe two or three in the
   lifetime of a personal config.

Items 1 and 2 are the return on this exercise. The ~90 lines saved are a side
effect.

### Suggested order

Convert the six files as data entry, in the audit's order, without trying to
hold the factory's internals in mind while doing it. After the third file,
reread `lib/mkAppModule.nix` once — it should read as obvious by then, having
been seen from the outside first. Use it, then understand it.

## What exists now

- `lib/mkAppModule.nix` — the factory (44 lines, comments included)
- `modules/torrent.nix` — 28 lines → 18, now a call site

The import in `modules/profiles/workstation.nix:48` (`../torrent.nix`) did not
change, and does not need to. That is the whole trick to this being low-risk:
`torrent.nix` is still a file that evaluates to a module. It just computes that
module instead of writing it out.

## The factory

```nix
{ name, description, apps }:        # 1. called at import time

moduleArgs@{ config, lib, pkgs, inputs, ... }:   # 2. THIS is the module
let
  cfg = config.workstation.${name};
  rows = apps moduleArgs;
in
{
  options.workstation.${name} = {
    enable = lib.mkEnableOption description;
  }
  // lib.mapAttrs (
    attr: row:
    lib.mkEnableOption (row.description or attr) // { default = row.default or true; }
  ) rows;

  config = lib.mkIf cfg.enable {
    environment.systemPackages = lib.mapAttrsToList (_: row: row.package) (
      lib.filterAttrs (attr: _: cfg.${attr}) rows
    );
  };
}
```

## The call site

```nix
import ../lib/mkAppModule.nix {
  name = "torrent";
  description = "Torrent client (qBittorrent)";

  apps =
    { pkgs, ... }:
    {
      qbittorrent = {
        package = pkgs.qbittorrent;
        description = "qBittorrent";
      };
    };
}
```

---

## The six things this teaches

### 1. Two nested lambdas, and only the second one is the module

This is the part that trips everyone up. There are two separate function calls
happening at two different times:

```
import ../lib/mkAppModule.nix { name = "torrent"; ... }
└─ runs once, when the file is imported
   └─ returns: { config, lib, pkgs, inputs, ... }: { options = ...; config = ...; }
      └─ runs later, during evalModules, possibly several times
```

So `modules/torrent.nix` evaluates to a *function*, and the module system is
perfectly happy with that — `imports = [ ../torrent.nix ]` has always accepted
a function. Nothing about the import mechanism needed to change.

Read the factory bottom-up: the last lambda is the ordinary module you already
know how to write. Everything above it is just parameters closing over it.

### 2. Option declarations are ordinary data, so you can build them with mapAttrs

```nix
options.workstation.${name} = { enable = ...; } // lib.mapAttrs mkOpt rows;
```

`options` is an attrset like any other. `mkEnableOption` returns a value. So a
declaration can be *computed* — one `mapAttrs` replaces N hand-written option
blocks. Most people write modules for years without noticing this, because
every example shows options written out literally.

Worth knowing: because this is `//` on the left, an app named `enable` would
silently clobber the suite's own `enable` flag. Not a problem for any of the
seven files, but that is the sharp edge of merging computed attrs into a
literal.

### 3. Dynamic attribute access, and why laziness makes it safe

`config.workstation.${name}` and `cfg.${attr}` build the attribute path from a
string at evaluation time. The reason this does not blow up is laziness:

- `cfg` is only forced inside `lib.mkIf cfg.enable`
- `cfg.${attr}` is only forced for rows that reach `filterAttrs`
- `row.package` is only forced for rows that survive it

That last one matters in practice. `pkgs.qbittorrent` in the table is not
evaluated unless the toggle is on, which is why a table can mention packages
that would not even evaluate on another platform.

### 4. filterAttrs + mapAttrsToList replaces the `++` chain

Before, each app cost a line that grows the file:

```nix
lib.optionals cfg.jellyfin [ pkgs.jellyfin-desktop ]
++ lib.optionals cfg.feishin [ pkgs.feishin ]
++ ...
```

After, it is fixed size no matter how many apps: filter the table by its
toggle, then map what is left to packages. "Filter then map" instead of
"concatenate N conditionals" is the actual refactor; the factory is just where
it lives.

### 5. The `//` precedence you were already relying on

```nix
lib.mkEnableOption "qBittorrent" // { default = true; }
```

parses as `(lib.mkEnableOption "qBittorrent") // { default = true; }`, because
function application binds tighter than `//`. Your original seven files all
depend on this; the factory inherits it unchanged. If application bound looser
you would be passing the attrset as a second argument instead, and the error
would be confusing.

### 6. `moduleArgs@{ ... }` does NOT give you pkgs — the real gotcha

My first attempt wrote the formals as `moduleArgs@{ config, lib, ... }` and
failed:

```
error: function 'apps' called without required argument 'pkgs'
```

The reason is worth internalising, because it contradicts what `...` looks like
it means. In `nixpkgs/lib/modules.nix`, a module function is applied roughly
like this:

```nix
extraArgs = mapAttrs (name: _: args.${name} or config._module.args.${name})
                     (functionArgs f);
in f (args // extraArgs)
```

`pkgs` is not a plain argument — it lives in `config._module.args`, and it gets
injected **only if the function names it in its formals**. `functionArgs` reads
the declared parameter names; `...` is not a name, it only means "tolerate
extras". So:

- `{ config, lib, ... }` → `pkgs` never injected, `moduleArgs` lacks it
- `{ config, lib, pkgs, ... }` → injected, available

Hence the explicit list `{ config, lib, pkgs, inputs, ... }` in the factory.
The cost is that the arg list is hardcoded: a row wanting some arg beyond those
four would hit the same error. The general escape hatch is
`lib.setFunctionArgs`, which lets you attach *computed* formals to a function
so the module system injects exactly what the `apps` table asks for. Not worth
the obscurity for seven files, but that is the tool if it ever comes up.

---

## Why `apps` is a function of the module args

`modules/ai.nix:29` is the reason:

```nix
inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.grok
```

A row cannot just be a package *name* looked up in `pkgs`, because one of the
seven files installs something from a flake input. Making the whole table a
function of the module args (`apps = { pkgs, ... }: { ... }`) costs one lambda
per file and handles `pkgs`, `inputs`, and `pkgs.stdenv` uniformly. The
alternative — a bare string like `package = "qbittorrent"` with
`pkgs.${row.package}` — is terser but cannot express `ai.nix` at all, and turns
a typo into a worse error message.

## How it was verified

Package-set equality across all three laptops, before and after:

```
prometheus  365 pkgs  IDENTICAL
tomato      349 pkgs  IDENTICAL
potato      275 pkgs  IDENTICAL
```

```sh
nix eval --raw ".#nixosConfigurations.$h.config.environment.systemPackages" \
  --apply 'ps: builtins.concatStringsSep "\n" (builtins.sort (a: b: a < b) (map (p: p.name or "?") ps))'
```

Also checked, because an identical package list does not prove the option
surface survived:

- `options.workstation.torrent.qbittorrent` → `{ default = true; type = "bool";
  description = "Whether to enable qBittorrent."; }`, unchanged
- negative test: `qbittorrent = false` via `extendModules` → package removed, so
  the toggle still works rather than being ignored
- `nix fmt — --check` passes on both files (CI enforces this at
  `.github/workflows/ci.yml:103`)

One operational note: flakes only see git-tracked files, so a new file under
`lib/` evaluates to "path not tracked by Git" until `git add`. The factory is
staged for that reason; nothing is committed.

## Honest accounting of line count

This first conversion **adds** lines: 44 (factory) + 18 (call site) = 62, where
there used to be 28. `torrent.nix` has one app, so it is the worst possible
case for a table-driven helper, and it was chosen for exactly that reason — it
is the cheapest place to prove the shape works.

How much the rest save depends entirely on **how verbose a row is**, and that is
not a free choice: `nixfmt` decides. It expands any multi-attribute row onto
one line per field, so a row written compactly as
`gimp = { package = pkgs.gimp; description = "Gimp"; };` is reformatted by CI
into four lines whether you like it or not. Measured, not guessed:

| row style | creative.nix | option description becomes |
|---|---|---|
| `gimp = { package = ...; description = "Gimp"; };` | 21 lines | `Whether to enable Gimp.` |
| mixed: bare rows, `description` only where it helps | 15 lines | mixture |
| `gimp.package = pkgs.gimp;` | **12 lines** | `Whether to enable gimp.` |

The one-line form survives `nixfmt` untouched, because a single `a.b = c;`
binding has nothing to expand. That is what makes the difference between the
helper barely paying for itself and actually earning its keep:

| file | now | terse call site | saved |
|---|---|---|---|
| `creative.nix` | 30 | 12 | 18 |
| `books.nix` | 34 | ~16 | ~18 |
| `comms.nix` | 34 | ~17 | ~17 |
| `office.nix` | 31 | ~12 | ~19 |
| `media.nix` | 43 | ~15 | ~28 |
| `ai.nix` | 38 | ~15 | ~23 |

Roughly 120 lines back across the six, against the factory's 44, so the whole
set of seven goes from 238 lines to about 149. The audit's ~140 estimate is
reachable, but only via the terse row style, and only once potato's opt-out
blocks shrink too (its P1 point).

The cost of terseness is that `description` falls back to the attribute name, so
`nixos-option workstation.creative.gimp` reads "Whether to enable gimp." rather
than "Whether to enable Gimp.". That is cosmetic — it appears in generated
option docs, never in behaviour — but it is a real change, so it is a decision
to make deliberately rather than discover.

## What this does not fix

The audit's P1 point is separate and bigger: every app still defaults to
`true`, so a device that wants only mpv must opt *out* of everything else
(`potato:171-179` spends 6 lines on it). The table makes that *fixable* — the
row already carries `default` as data — but exposing something like
`apps = listOf (enum (attrNames rows))` is a different change with a different
blast radius. Worth doing separately, not bundled into this.

`gaming.nix` and `browser.nix` stay hand-written: they set more than
`systemPackages`, and the factory deliberately cannot express that. If
`torrent.nix` ever needs those firewall ports, it graduates back to a normal
module — which is why that note is preserved at the top of the file.

---

# Plan: converting `creative.nix` yourself

`modules/creative.nix` is 30 lines, three apps, all defaulting to `true`. It is
the right second file because it has no `default = false` row and no flake
input to reach for, but it *does* have the `obs` -> `obs-studio` name mismatch,
which is the thing a row field exists to absorb.

## Step 0 — decide the row style first

Pick one before you type, because it sets the pattern for the remaining five
files and `nixfmt` will not let you be inconsistent-but-compact. The three
options and their real line counts are in the table above. The middle one is
probably the right call: bare rows where the attribute name already reads
fine, and an explicit `description` only where it does not.

## Step 1 — capture the baseline

The whole safety net for this refactor is "prove the evaluated result did not
move", so take the reading *before* editing:

```sh
cd /home/sid/nixos
S=/tmp/creative-check && mkdir -p $S
for h in prometheus tomato potato; do
  nix eval --raw ".#nixosConfigurations.$h.config.environment.systemPackages" \
    --apply 'ps: builtins.concatStringsSep "\n" (builtins.sort (a: b: a < b) (map (p: p.name or "?") ps))' \
    > $S/before-$h.txt
done
wc -l $S/before-*.txt
```

Expect 365 / 349 / 275. Confirm the three creative packages are actually in
there, or the comparison proves nothing:

```sh
grep -E 'gimp|audacity|obs-studio' $S/before-prometheus.txt
```

## Step 2 — write the call site

Replace the entire contents of `modules/creative.nix` with this (mixed style —
`gimp` and `audacity` read fine bare, `obs` does not):

```nix
import ../lib/mkAppModule.nix {
  name = "creative";
  description = "Creative apps suite";

  apps =
    { pkgs, ... }:
    {
      gimp.package = pkgs.gimp;
      audacity.package = pkgs.audacity;

      # Option is `obs`, package is `obs-studio`.
      obs = {
        package = pkgs.obs-studio;
        description = "OBS";
      };
    };
}
```

Three things to notice as you write it:

- **`enable` is not in the table.** The factory adds it from the
  `description` argument. Writing an `enable` row would silently clobber the
  suite's own flag via the `//`.
- **`default` is absent everywhere**, because all three are `true` and the
  factory's fallback is `row.default or true`. Only write `default` when it is
  `false`.
- **Do not touch `modules/profiles/workstation.nix`.** Its `../creative.nix` on
  line 43 keeps working, because the file still evaluates to a module.

## Step 3 — format

CI checks this, so do it before you compare:

```sh
nix fmt -- modules/creative.nix
nix fmt -- --check modules/creative.nix
```

If `nix fmt` reflows your rows into 4-line blocks, that is the expansion
described above — not an error, just nixfmt disagreeing with your line budget.

## Step 4 — prove nothing moved

```sh
for h in prometheus tomato potato; do
  nix eval --raw ".#nixosConfigurations.$h.config.environment.systemPackages" \
    --apply 'ps: builtins.concatStringsSep "\n" (builtins.sort (a: b: a < b) (map (p: p.name or "?") ps))' \
    > $S/after-$h.txt
  echo "-- $h"; diff $S/before-$h.txt $S/after-$h.txt && echo "   identical"
done
```

A derivation comparison is the stronger check, but **expect it to differ for
any module with more than one app** — see the ordering note in the media.nix
sample below. It was identical for `torrent.nix` only because `torrent.nix`
installs a single package. For `creative.nix` (three apps) the sorted sets
above are the check that matters, and a changed `.drv` is expected:

```sh
# commit your creative.nix change first, or compare against a stash
nix eval --raw ".#nixosConfigurations.potato.config.system.build.toplevel.drvPath"
nix eval --raw "git+file:///home/sid/nixos#nixosConfigurations.potato.config.system.build.toplevel.drvPath"
```

Identical `.drv` paths means the refactor is provably pure syntax. That is what
came back for potato and prometheus after `torrent.nix`.

## Step 5 — check the toggle still toggles

An identical package list does **not** prove the options survived; a module
that declared no options at all and hardcoded the packages would also pass
Step 4. So test one negatively:

```sh
nix eval --impure --raw --expr '
let
  f = builtins.getFlake "/home/sid/nixos";
  sys = f.nixosConfigurations.potato.extendModules {
    modules = [ { workstation.creative.obs = false; } ];
  };
in
  if builtins.any (p: builtins.match "obs-studio.*" (p.name or "") != null)
                  sys.config.environment.systemPackages
  then "STILL PRESENT (bug)" else "removed as expected"
'
```

`obs` is the one worth testing rather than `gimp`, because it is the row where
the option name and the package name differ — exactly where a mistake in the
table would hide.

## What will go wrong

- **`error: attribute 'obs-studio' missing`** — typo in the package. Dynamic
  lookup is not involved here (you wrote `pkgs.obs-studio` directly), so the
  error names the attribute and the line. This is why rows hold package
  *values* and not name strings.
- **`function 'apps' called without required argument 'pkgs'`** — you wrote
  `apps = { ... }: ...` without naming `pkgs` in the inner formals, or you
  wrote `apps` as a plain attrset instead of a function. See the gotcha in
  section 6: `...` tolerates extras, it does not request them.
- **`The option 'workstation.creative.gimp' does not exist`** — the file no
  longer evaluates to a module function, usually because the `import` line
  acquired a `let ... in` or a stray argument. `nix eval -f modules/creative.nix`
  should error with something about a missing `name`/`description`/`apps`
  argument, which confirms it is still the right *shape*.

## When you are done

`books.nix` is the natural third: four apps, and `komga` is the first row that
needs `default = false`, so it is where you confirm the `row.default or true`
fallback behaves. `ai.nix` should be last, since its grok row is the one that
reaches into `inputs` and will tell you whether the explicit formals in the
factory are sufficient.

---

# Sample: `media.nix` before and after

Six apps, all defaulting to `true`, and one name mismatch
(`jellyfin` -> `jellyfin-desktop`). The biggest of the seven files, so it shows
the shape at full size.

## Before (43 lines)

```nix
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.workstation.media;
in
{
  options.workstation.media = {
    enable = lib.mkEnableOption "Media consumption & management tools";

    jellyfin = lib.mkEnableOption "Jellyfin desktop client" // {
      default = true;
    };
    feishin = lib.mkEnableOption "Feishin (Subsonic client)" // {
      default = true;
    };
    picard = lib.mkEnableOption "MusicBrainz Picard" // {
      default = true;
    };
    termusic = lib.mkEnableOption "Termusic (terminal music player)" // {
      default = true;
    };
    vlc = lib.mkEnableOption "VLC media player" // {
      default = true;
    };
    mpv = lib.mkEnableOption "MPV media player" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      lib.optionals cfg.jellyfin [ pkgs.jellyfin-desktop ]
      ++ lib.optionals cfg.feishin [ pkgs.feishin ]
      ++ lib.optionals cfg.picard [ pkgs.picard ]
      ++ lib.optionals cfg.termusic [ pkgs.termusic ]
      ++ lib.optionals cfg.vlc [ pkgs.vlc ]
      ++ lib.optionals cfg.mpv [ pkgs.mpv ];
  };
}
```

## After, mixed style (29 lines)

Verified `nixfmt`-clean exactly as written, so this is what the file looks like
after `nix fmt`, not before:

```nix
import ../lib/mkAppModule.nix {
  name = "media";
  description = "Media consumption & management tools";

  apps =
    { pkgs, ... }:
    {
      vlc.package = pkgs.vlc;
      mpv.package = pkgs.mpv;

      # Option is `jellyfin`, package is `jellyfin-desktop`.
      jellyfin = {
        package = pkgs.jellyfin-desktop;
        description = "Jellyfin desktop client";
      };
      feishin = {
        package = pkgs.feishin;
        description = "Feishin (Subsonic client)";
      };
      picard = {
        package = pkgs.picard;
        description = "MusicBrainz Picard";
      };
      termusic = {
        package = pkgs.termusic;
        description = "Termusic (terminal music player)";
      };
    };
}
```

`vlc` and `mpv` go bare because "Whether to enable vlc." loses nothing. The
other four keep a `description` because the attribute name genuinely is less
informative than the text: "feishin" does not say Subsonic client, and
"picard" does not say MusicBrainz.

## After, fully terse (15 lines)

```nix
import ../lib/mkAppModule.nix {
  name = "media";
  description = "Media consumption & management tools";

  apps =
    { pkgs, ... }:
    {
      vlc.package = pkgs.vlc;
      mpv.package = pkgs.mpv;
      feishin.package = pkgs.feishin;
      picard.package = pkgs.picard;
      termusic.package = pkgs.termusic;
      jellyfin.package = pkgs.jellyfin-desktop;
    };
}
```

## Side by side

| | lines | `nixos-option` text |
|---|---|---|
| before | 43 | `Whether to enable MusicBrainz Picard.` |
| mixed | **29** | same for the four that keep a description |
| terse | **15** | `Whether to enable picard.` |

The 28-line saving quoted in the table earlier assumed the terse style. The
mixed style saves 14 and keeps the option docs meaningful, which for this file
is probably the better trade — `media.nix` is the one file where the
descriptions carry real information.

## The thing this sample uncovered: package order changes

Testing the sample in a throwaway worktree turned up something the `torrent.nix`
conversion could not have revealed. The package **set** is unchanged, but the
**order** is not:

```
before:  jellyfin-desktop  picard  termusic  vlc  mpv-with-scripts
after:   jellyfin-desktop  mpv-with-scripts  picard  termusic  vlc
```

`mapAttrsToList` walks an attrset in alphabetical key order, because Nix
attrsets have no insertion order to preserve. The handwritten `++` chain
emitted packages in whatever order they were written. So converting any module
with more than one app reorders `environment.systemPackages`.

Measured consequence, comparing two worktrees in the same dirty state so only
`media.nix` differed:

```
potato      IDENTICAL   (only mpv enabled -- one package, nothing to reorder)
prometheus  DIFFERS
tomato      DIFFERS
```

What it does and does not mean:

- **Does** mean a rebuild. The system `.drv` changes, so `nh os switch` has
  real work to do after converting a multi-app file. The `torrent.nix` commit
  was a genuine no-op; this will not be.
- **Does** mean `environment.systemPackages` order is not purely cosmetic:
  the list is handed to `buildEnv`, which uses order to resolve collisions when
  two packages ship the same file path. None of these six collide, but that is
  the reason the derivation is allowed to care.
- **Does not** mean anything is broken. Same packages, same options, same
  defaults.

It cannot be avoided while rows live in an attrset — preserving author order
would mean a list of rows, which costs the `gimp.package = ...` terseness and
the attribute-name-as-option-name trick. Accepting one reordering rebuild per
file is the better deal.

**So adjust the expectation from Step 4:** for a multi-app file, compare the
*sorted* package sets and require those to be identical. A changed `.drv` is
the correct result, not a failure. The sorted-set check alone would have
passed every variant above, including a buggy one, which is why Step 5's
negative test is the part that actually catches mistakes.

---

# Where to disable an app

`description` and `default` are independent row fields. The terse style drops
only the *help text*, so it has no effect on what can be turned off or where.
Three separate layers, and the refactor changes none of them:

| scope | where | how |
|---|---|---|
| **fleet-wide** | `modules/media.nix`, in the row | `feishin.default = false;` |
| **one machine** | `devices/laptop/*/default.nix` | `workstation.media.feishin = false;` |
| **whole suite** | device file, or `profile.full` | `workstation.media.enable = false;` |

Per-machine is exactly what the devices already do, and it keeps working
untouched: `devices/laptop/potato/default.nix:182-191` sets six
`workstation.media.*` values and the converted module still declares every one
of those options under the same name.

## Fleet-wide off without losing terseness

Written as a block, an off-by-default row costs four lines after `nixfmt`:

```nix
feishin = {
  package = pkgs.feishin;
  default = false;
};
```

Two separate one-line bindings are legal Nix and `nixfmt` leaves them exactly
as written, so the same thing costs two:

```nix
# Off fleet-wide; two one-line bindings instead of a 4-line block.
feishin.package = pkgs.feishin;
feishin.default = false;
```

Both forms build the identical row — `feishin` is one attribute whose value is
assembled from two paths.

## Precedence

Tested against the factory with `evalModules`, suite enabled in all three runs:

```
fleet_default    [jellyfin-desktop mpv picard termusic vlc]           feishin off everywhere
machine_opt_in   [feishin jellyfin-desktop mpv picard termusic vlc]   one box turns it back on
machine_opt_out  [jellyfin-desktop mpv termusic]                      vlc + picard off on one box
```

The device file wins over the row's `default`, in both directions: a machine can
re-enable something the fleet has switched off. That is ordinary option merging
-- the row's `default` is a default, not a constraint. Nothing special had to be
built for it.

## Which rows need this

Three of the remaining files have a `default = false` row to carry over, so this
is not a one-off:

- `modules/books.nix:15` — `komga`
- `modules/comms.nix:24` — `kotatogram`
- `modules/ai.nix:22` — `lmstudio`

`modules/office.nix:21` has a commented-out `libreoffice` row that would be a
fourth if it were ever enabled.

## The limit of this, and the P1 item

Every row defaults to `true`, so "this machine wants only mpv" is expressed by
opting *out* of everything else. That is why potato spends eight lines listing
five `false` values to end up with one media player. Setting
`default = false` fleet-wide only helps when *most* machines do not want the
app; it does nothing for the machine that wants almost nothing.

That is the audit's P1 point, and the table makes it fixable rather than fixed:
`default` is data now, so an explicit allow-list option — something like
`apps = [ "mpv" ]` living alongside the toggles — would let potato state what
it wants instead of enumerating what it does not. Separate change, wider blast
radius, worth doing on its own rather than bundled into a conversion.

---

# Sample: a `toys.nix` group

From the `packages.nix` grouping proposal: the eight novelty packages currently
buried in `appsPackages`. This is the **best** `mkAppModule` fit of anything in
the config — better than `media.nix` — because every one of the eight is a
single package whose nixpkgs attribute name already equals the option name it
would want. No name mismatches to absorb, nothing needing a `default`.

Today these eight live as eight lines inside a 36-item list, which means there
is no way to switch them off without also losing the other 28 desktop apps.

## The module

Verified `nixfmt`-clean exactly as written, 24 lines:

```nix
import ../lib/mkAppModule.nix {
  name = "toys";
  description = "Terminal novelties";

  apps =
    { pkgs, ... }:
    {
      cbonsai.package = pkgs.cbonsai;
      cmatrix.package = pkgs.cmatrix;
      cowsay.package = pkgs.cowsay;
      ponysay.package = pkgs.ponysay;
      upiano.package = pkgs.upiano;
      cool-retro-term.package = pkgs.cool-retro-term;

      genact = {
        package = pkgs.genact;
        description = "genact (fake activity generator)";
      };
      pay-respects = {
        package = pkgs.pay-respects;
        description = "pay-respects (command-not-found helper)";
      };
    };
}
```

Six rows go bare because the name says it. `genact` and `pay-respects` keep a
description because neither name tells you what it does. Fully terse — all
eight bare — is 17 lines.

## Hyphenated names work

`cool-retro-term` and `pay-respects` contain hyphens, which makes them both
attribute names in the table *and* option names under
`workstation.toys.*`. Nix allows hyphens in unquoted identifiers, so this needs
no quoting or escaping, and the factory's `cfg.${attr}` lookup handles them.
Verified with `evalModules`:

```
suite_off      []
suite_on       [cbonsai cmatrix cool-retro-term cowsay genact pay-respects ponysay upiano]
hyphen_toggle  [cbonsai cmatrix cowsay genact ponysay upiano]      cool-retro-term + pay-respects off
option text    "Whether to enable pay-respects (command-not-found helper)."
```

The `enable` gate, the per-app toggles and the hyphenated option names all
behave. `ai.nix` already ships a hyphenated option (`code-cursor`), so this is
consistent with what the config does today.

## Wiring it up

Three edits beyond the file itself:

1. `modules/profiles/workstation.nix` — add `../toys.nix` to `imports`
2. `modules/profiles/workstation.nix` — `toys.enable = lib.mkDefault true;`
   alongside the other profile defaults
3. `modules/packages.nix` — delete the eight names from `appsPackages`

## This one costs lines

Being honest about the arithmetic, because it runs the other way from the
earlier conversions:

```
modules/packages.nix     -8   (eight names leave appsPackages)
modules/toys.nix        +24   (new file)
workstation.nix          +2   (import + profile default)
                      -----
net                     +18
```

What it buys is a dial that does not exist today: `toys.enable = false` on one
machine, one line, without touching the other 28 desktop apps. That is worth
it if some machine actually wants that. If no machine does, this is 18 lines
bought for nothing.

**The genuinely minimal option is a third one:** if `cbonsai`, `cmatrix`,
`ponysay`, `cowsay` and `genact` are not actually used, deleting them from
`appsPackages` removes five lines and needs no module, no option and no toggle.
Making something configurable is the more expensive answer than removing it.
Worth asking which of the eight have been run in the last year before building
a module to switch them off.

---

# Sample: a grouped `diagnostics.nix`

Short answer to "can we group all these packages under one name": yes, but not
with `mkAppModule` as it stands. Grouped rows need three things it does not
have.

**Note on the source:** this is written against a *proposed* 10-group
diagnostics module, not the file on disk. `modules/diagnostics.nix` is
currently 29 lines with two toggles, `ventoy` and `smartmontools`.

## Three extensions the grouped shape needs

| extension | why |
|---|---|
| `packages = [ ... ]` | a row holds a list, where `mkAppModule` takes one `package` |
| `extraConfig = { ... }` | `storage` wants `services.smartd`, `network` wants `programs.mtr`, `ventoy` wants an `allowInsecurePredicate` |
| `defaultEnable = false` | diagnostics groups are **opt-in**; `mkAppModule` hardcodes opt-out (`default = true`) |

The third is the real footgun. `mkAppModule`'s `row.default or true` suits the
app suites, where a host opts out of what it does not want. Diagnostics is the
opposite: a host turns on the two groups it needs. Without a `defaultEnable`
knob, every row would have to carry `default = false` by hand — nine extra
lines and nine chances to forget one, where forgetting means a host silently
installs 30 diagnostic packages.

Worth knowing: **the diagnostics.nix on disk today already cannot be converted
with `mkAppModule`**, because of its `nixpkgs.config.allowInsecurePredicate`.
Any diagnostics conversion needs `extraConfig` whether or not the groups land.

## The extended factory (44 lines, same size as mkAppModule)

```nix
{
  name,
  description,
  apps,
  defaultEnable ? true,
}:

moduleArgs@{ config, lib, pkgs, inputs, ... }:
let
  cfg = config.workstation.${name};
  rows = apps moduleArgs;

  rowPackages = row: lib.optional (row ? package) row.package ++ (row.packages or [ ]);
  enabled = lib.filterAttrs (attr: _: cfg.${attr}) rows;
in
{
  options.workstation.${name} = {
    enable = lib.mkEnableOption description;
  }
  // lib.mapAttrs (
    attr: row:
    lib.mkEnableOption (row.description or attr)
    // {
      default = row.default or defaultEnable;
    }
  ) rows;

  config = lib.mkIf cfg.enable (
    lib.mkMerge (
      [ { environment.systemPackages = lib.concatMap rowPackages (lib.attrValues enabled); } ]
      ++ lib.mapAttrsToList (attr: row: lib.mkIf cfg.${attr} (row.extraConfig or { })) rows
    )
  );
}
```

Two details worth reading twice. `rowPackages` accepts *either* `package` or
`packages`, so this stays backward compatible with every call site written so
far — `torrent.nix` keeps working unchanged. And the `extraConfig` merge maps
over **all** rows rather than the enabled ones, because `lib.mkIf` defers the
decision to the module system; filtering first would work too but would force
every toggle earlier than necessary.

## The call site

`nixfmt`-clean exactly as written:

```nix
import ../lib/mkGroupModule.nix {
  name = "diagnostics";
  description = "diagnostics tools";
  defaultEnable = false; # opt-in: a host turns on only the groups it needs

  apps =
    { pkgs, lib, ... }:
    {
      ventoy = {
        packages = [ pkgs.ventoy ];
        description = "ventoy usb boot creator";
        extraConfig.nixpkgs.config.allowInsecurePredicate =
          pkg: builtins.elem (lib.getName pkg) [ "ventoy" ];
      };

      storage = {
        description = "disk health, recovery and fake-USB tests";
        packages = with pkgs; [
          smartmontools
          nvme-cli
          f3
          testdisk
          ddrescue
          hdparm
        ];
        extraConfig = {
          services.smartd.enable = true;
          services.fwupd.enable = true;
        };
      };

      hardware = {
        description = "hardware inventory tools";
        packages = with pkgs; [
          pciutils
          usbutils
          lshw
          dmidecode
          inxi
        ];
      };

      stress = {
        description = "sensors and stress testing";
        packages = with pkgs; [
          lm_sensors
          stress-ng
          s-tui
        ];
      };

      amdgpu = {
        description = "AMD GPU monitoring";
        packages = with pkgs; [
          amdgpu_top
          nvtopPackages.amd
          vulkan-tools
          mesa-demos
          clinfo
        ];
      };

      power = {
        description = "battery and power diagnostics";
        packages = with pkgs; [
          powertop
          acpi
        ];
      };

      network = {
        description = "network diagnostics";
        packages = with pkgs; [
          iperf3
          ethtool
          tcpdump
        ];
        extraConfig.programs.mtr.enable = true;
      };

      nixTools = {
        description = "Nix closure and generation inspection";
        packages = with pkgs; [
          nix-tree
          nvd
          nix-diff
        ];
      };

      # No packages at all -- a boot menu entry only.
      memtest = {
        description = "Memtest86+ boot menu entry (systemd-boot)";
        extraConfig.boot.loader.systemd-boot.memtest86.enable = true;
      };
    };
}
```

`memtest` is the interesting row: no `package`, no `packages`, only
`extraConfig`. `rowPackages` returns `[ ]` for it and the option still exists
and still gates its `extraConfig`.

## Verified

Evaluated with `evalModules` against stub declarations for the five non-package
options the rows touch:

```
scenario           pkgs  smartd  fwupd   mtr  memtest86  ventoy-predicate
suite_off             0   False  False  False    False    False
all_opt_in_off        0   False  False  False    False    False     defaultEnable = false works
storage_only          6    True   True  False    False    False
memtest_only          0   False  False  False     True    False     packageless row
net_and_ventoy        4   False  False   True    False     True     3 net + 1 ventoy
```

## Line count, honestly measured

The hand-written version looks like 47 lines, but it is not `nixfmt`-clean --
it packs each group's packages onto one line, and `nixfmt` expands every
`with pkgs; [ ... ]` list to one item per line regardless of how short it is
(even `[ powertop acpi ]` becomes four lines). Run through the repo's own
formatter:

| | lines |
|---|---|
| hand-written, as pasted | 47 |
| hand-written, after `nix fmt` | **108** |
| table form, after `nix fmt` | **96** |
| shared `mkGroupModule.nix` | 44 |

So the table form is 12 lines shorter than the hand-written one it replaces,
and the 44-line factory is then shared with every other grouped module. The
original 47-line figure is not reachable in this repo — CI would reject it.

This is the clearest case so far *for* the helper, and the reason is not
terseness: it is that the per-row `extraConfig` turns four separate
`lib.mkIf` blocks in a `lib.mkMerge` list into one field sitting next to the
packages it belongs with.


=============

Two pointers for writing it from scratch, and then I'll get out of the way:

The error you'll hit first is almost certainly function 'apps' called without required argument 'pkgs'. When it comes, it's section 6 — name pkgs in the module's formals, because ... tolerates extra args but doesn't request them. Knowing that error is coming makes it a five-second fix instead of an hour.

If it stops making sense, write the module you already know by hand first, then wrap it. Start from { config, lib, pkgs, ... }: { options = ...; config = ...; } for one specific suite, get it working, and only then pull name/description/apps out in front of it. That's the order the factory was actually built in, and it's easier than trying to write all three layers at once.

The doc has the two tests worth copying when you get there — the sorted package-set diff and the extendModules negative test. The second one is what catches real mistakes.
