
Your config is split into two kinds of files.

The shared file (the "profile")
modules/profiles/workstation.nix is a shared list of features that every one of your machines gets. Line 89 says:
tmux.enable = lib.mkDefault true;
In plain words: "turn tmux on, but only as a suggestion." lib.mkDefault is what makes it a suggestion: it's a weak value, and any machine is allowed to override it.

The machine file
devices/laptop/potato/default.nix is the config for this laptop (potato) only. It already pulls in the shared profile (line 10) and then changes some of its settings. For example, around line 140 you already set diagnostics.enable = true;.

When the two files disagree, Nix picks the machine file's plain value over the profile's weak mkDefault value. So writing false in potato's file beats the profile's suggested true. (lib.mkForce is the opposite: a forced value that wins over almost everything. You don't need it here, because the profile only made a suggestion.)

What to type
In devices/laptop/potato/default.nix there's a block that starts at line 130 with workstation = {. Add one line inside it, for example right after the webcam line:

    workstation = {
      profile = {
        ...
      };

      baseline.webcam = false; # see the uvcvideo note above
      tmux.enable = false;     # ← add this line

      diagnostics = {

Leave out the workstation. prefix here. You're already inside workstation = { ... }, so tmux.enable means workstation.tmux.enable.

The other option I mentioned
If you edited line 89 of the shared profile instead, tmux would turn off on every machine that uses the profile, not just potato. Editing potato's file is the smaller, safer change, so go with that.

After that, follow step 3 from before: stage the files, run nh os switch, and open a new terminal.


--------------------------

What if I want herder to be enabled and Kleemux to be disabled on all the machines?

Both are easy, and herdr is already covered.

1. Disable tmux on all machines

All three machines (prometheus, karuppu, potato) load the shared profile, so you only need to change it there. In modules/profiles/workstation.nix, line 89, change:
      tmux.enable = lib.mkDefault true;
to:
      tmux.enable = lib.mkDefault false;
Every machine now gets "off" as its default. You can keep mkDefault: it still lets a single machine turn tmux back on with workstation.tmux.enable = true; in its own file.

Two follow-ups:
- Skip the potato-only line from my last message. It would do nothing extra. If you already added it, it's harmless, but you can delete it.
- The auto-attach block in home/zsh.nix is shared too. All three machines use that file, so the change you already made there applies everywhere. You could also comment out the tm = "tmux"; alias at line 28.

2. herdr on every machine

You don't need to do anything. herdr has two parts, and both already reach every machine.

The program itself is in the "tools" package list in modules/packages.nix, line 14. The shared profile switches that list on for all machines (modules/profiles/workstation.nix:73, tools = lib.mkDefault true;).

Its config file comes from home/herdr.nix, which flake.nix loads for every machine:
- prometheus and karuppu get it through baseHmImports (line 103).
- potato has its own shorter list, which also includes it (line 179).

Then apply it

git add modules/profiles/workstation.nix home/zsh.nix
nh os switch
That rebuilds only the machine you run it on. Run it on each machine (after git pull there if they share this repo through a remote) and open a new terminal.

✻ Cogitated for 13s · done 10:30 AM

──────────────────────────────────────────────────────────────────────────────────────────────────────
❯ done, check if it looks right
