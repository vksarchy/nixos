# Local AI on tomato — How It Works

A small language model running in the terminal on a 2019 budget laptop, with
no Docker, no Ollama, no Python, and no web UI. One command: `ai`.

This document is the whole reasoning trail: why each piece was chosen, what the
unfamiliar words mean, what was measured, and what was rejected. The measured
numbers in here are from this machine, not from a vendor's slide.

---

## 1. The goal and the constraint

The goal was a chat with a small model in the terminal, plus one short command
to start it.

The constraint is the machine. `tomato` is an HP laptop with:

| Part | What it is | Why it matters here |
| --- | --- | --- |
| AMD Ryzen 5 3500U | 4 cores / 8 threads, "Picasso" (Zen+) | Does the actual maths |
| Radeon Vega 8 | Integrated GPU, no memory of its own | Shares the same RAM, and the same **memory bus** |
| 6.7 GiB RAM | Usually ~2-4 GiB actually free | The hard ceiling on model size |
| 11 GiB swap | 2.7 GiB zram + 8.8 GiB disk partition | Safety net, *not* usable space for a model |

The last row is the important one. Swap is not extra RAM. zram compresses
pages in RAM and costs CPU; the disk partition is a thousand times slower than
RAM. A language model touches **every one of its weights for every single
token it produces**. If any part of the model lands in swap, generation does
not slow down a little, it stops being usable. So the real budget is "what
fits in free RAM", which on this host is roughly 4 GiB with a desktop running.

Measured at the start:

```
               total        used        free      shared  buff/cache   available
Mem:           6.7Gi       2.7Gi       2.2Gi      140Mi       2.3Gi       4.0Gi
Swap:           11Gi       294Mi        11Gi
```

Disk was never a concern: 286 GiB free.

---

## 2. Why llama.cpp, and why not the alternatives

**llama.cpp** is a C++ program that runs a language model. That is all it is.
No daemon, no container, no Python interpreter, no package index of its own.
It reads one model file and writes tokens to your terminal. On a RAM-starved
machine that minimalism is the whole point: every megabyte spent on a runtime
is a megabyte not spent on the model.

What was explicitly ruled out, and why it would have hurt:

- **Ollama** — a background server that wraps llama.cpp. It keeps a daemon
  resident, holds models in its own store, and adds a management layer over
  the thing that does the work. On this machine the daemon's idle footprint
  competes with the model. (Note: `modules/stt.nix` in this repo *does* have an
  Ollama integration for speech-to-text cleanup, and `prometheus` used to run
  it. That is a separate, older path and is disabled on tomato.)
- **Docker** — a second copy of a userland plus a container runtime, to run one
  static binary that Nix already builds reproducibly. Pure overhead.
- **A Python venv** — llama.cpp is C++. A venv would only be needed for a
  Python wrapper around it, which is a layer with no job to do here.
- **A browser web UI** — Firefox with one tab is comfortably 500 MB to 1 GB of
  RAM. That is most of a 1.7B model. The terminal is free.

---

## 3. What the model file actually is

### GGUF

**GGUF** is llama.cpp's model file format. It is a single flat file containing
the model's weights plus metadata (layer count, vocabulary, the chat template).
One file, memory-mapped straight off disk — which is why llama.cpp starts in
about a second and why the reported `CPU_Mapped model buffer size = 1043.68
MiB` is mapped rather than copied.

### Quantization, and what `Q4_K_M` means

A model is trained with each weight as a 16-bit number. 1.72 billion weights
at 16 bits is about 3.4 GiB — too big here. **Quantization** stores each
weight in fewer bits, trading a little accuracy for a lot of space.

`Q4_K_M` decodes as:

- **Q4** — roughly 4 bits per weight instead of 16, so about a quarter of the
  size.
- **K** — "K-quants", a smarter scheme than plain rounding. Weights are
  grouped into small blocks, and each block gets its own scale factor, so a
  block of small values keeps its precision instead of being flattened.
- **M** — "medium" of the S/M/L variants. It spends extra bits on the layers
  that are most sensitive to error (attention and the output layer) and saves
  bits elsewhere.

`Q4_K_M` is the standard default for good reason: it is close to the quality
of the unquantized model while being about 4x smaller. Our 1.72 B model lands
at **1.03 GiB**.

The files come from **unsloth** on HuggingFace, a group that publishes
well-made quantizations promptly. `llama-cli -hf <repo>:<quant>` downloads and
caches the file automatically, so no manual `wget` and no hash to maintain.

---

## 4. CPU vs GPU — the part that was actually surprising

This is where the investigation earned its keep, because the obvious answer
turned out to be wrong.

### What Vulkan is

**Vulkan** is a cross-platform API for talking to a GPU. It is best known for
graphics, but it also exposes *compute shaders* — small programs that run on
the GPU's many parallel cores. llama.cpp has a Vulkan backend that expresses
the model's matrix multiplications as compute shaders, so any GPU with a
Vulkan driver can run a model. On Linux, that avoids needing CUDA (NVIDIA) or
ROCm (AMD's own stack, which is large and does not officially support this
chip).

**RADV** is the open-source AMD Vulkan driver in Mesa, part of the normal
NixOS graphics stack. It reports this GPU as `RADV RAVEN` — "Raven" being the
codename for the Vega 8 generation.

Vulkan did work. It found the GPU immediately:

```
GPU0:
	deviceName = AMD Radeon Vega 8 Graphics (RADV RAVEN)
	deviceType = PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU

Available devices:
  Vulkan0: AMD Radeon Vega 8 Graphics (RADV RAVEN) (4463 MiB, 3576 MiB free)
```

### Why it was still slower

The benchmark, same binary, same model, GPU offload on (`ngl 99`) versus off
(`ngl 0`), four repetitions:

| Backend | Prompt processing | Token generation |
| --- | --- | --- |
| Vulkan (Vega 8) | 41.2 t/s | **5.2 t/s** |
| CPU (4 threads) | 41.9 t/s | **6.6 t/s** |

The GPU lost. The reason is in llama.cpp's own startup line:

```
AMD Radeon Vega 8 Graphics (RADV RAVEN) | uma: 1 | fp16: 1 | bf16: 0 |
warp size: 64 | shared memory: 65536 | int dot: 0 | matrix cores: none
```

Three of those flags explain everything:

- **`uma: 1`** — Unified Memory Architecture. The GPU has no memory of its
  own; that "4463 MiB" is carved out of the same 6.7 GiB system RAM. A
  discrete graphics card wins partly because it has its own very fast memory.
  This one does not. It reads weights over **the same memory bus as the CPU, at
  the same speed.**
- **`matrix cores: none`** — no dedicated matrix-multiply hardware (NVIDIA
  calls these tensor cores). That is the other half of why modern GPUs are
  fast at this, and it is absent.
- **`int dot: 0`** — no accelerated integer dot-product instruction, which is
  exactly the operation a 4-bit quantized model leans on hardest.

So the Vega 8 brings no faster memory and no specialist maths units. What it
does bring is an extra copy: data has to be handed across to the GPU and the
results handed back.

### Why generation is bound by memory, not arithmetic

Producing one token requires reading **the entire model** — all 1.03 GiB —
once. Generating 6.6 tokens per second therefore means moving about 6.8 GB per
second. That is roughly what this laptop's RAM can do, and it is the real
ceiling. The processor spends most of its time waiting for memory, not
calculating.

This is why the thread sweep was flat and noisy, all inside 5.8-8.2 t/s:

| Threads | 2 | 3 | 4 | 6 | 8 |
| --- | --- | --- | --- | --- | --- |
| Generation t/s | 5.76 | 7.29 | 6.48 | 7.47 | 5.96 |

Adding cores does not help when the bottleneck is the memory bus — they just
queue up waiting for the same data. (8 threads is slightly *worse*: those are
SMT threads sharing 4 physical cores' load/store units.) The default is left
alone; nothing to win here.

**Prompt processing is the opposite case.** Reading your input processes many
tokens at once, so each chunk of weights fetched from memory gets used for a
lot of arithmetic. That is a compute-bound workload, which is why the GPU at
least drew level there (41.2 vs 41.9 t/s) instead of losing badly.

### The conclusion

Vulkan is a dead end on this chip: slower generation, no prompt-processing
gain, and it would have meant carrying a non-default package override in the
config. The CPU build wins on both speed and simplicity. **The plain
`llama-cpp` from nixpkgs — already installed on this host — is the right
answer.**

A side note on the CPU build: llama.cpp ships several `libggml-cpu-*.so`
variants (`haswell`, `zen4`, `sandybridge`, ...) and picks the best one for
your processor at startup. Here it loads `libggml-cpu-haswell.so`, meaning it
is using AVX2 — the right choice for Zen+.

---

## 5. Choosing the model size

Two candidates were downloaded and run.

| Model | File size | Prompt | Generation | Verdict |
| --- | --- | --- | --- | --- |
| Qwen3 **1.7B** Q4_K_M | 1.03 GiB | 35.8 t/s | **6.6 - 8.9 t/s** | **Chosen** |
| Qwen3 **4B** Q4_K_M | ~2.5 GiB | 15.7 t/s | 3.3 t/s | Too slow |

The 4B *fits*. Swap moved by only about 120 MB while it ran, so it was not
thrashing — the honest test of "too big", and it passed. It was rejected for
being too **slow**: 3.3 tokens per second is roughly two words a second, slower
than reading aloud. The ratio is the giveaway — 2.4x the parameters, 2x the
memory traffic per token, and almost exactly half the speed. Memory bandwidth
again.

At 6-9 t/s the 1.7B is about conversational typing speed. Usable.

**Qwen3** was chosen as the family because the small Qwen3 models are unusually
strong for their size and have a 40,960-token trained context. Which leads
directly to the one flag that matters most.

---

## 6. The two flags that make it work

### `-c 4096` — the load-bearing flag

Besides the weights, a model needs a **KV cache**: for every token in the
conversation so far, it stores that token's computed "key" and "value" vectors
so they need not be recomputed for each new token. It is the model's working
memory of the conversation, and it grows linearly with context length.

For this model the cost per token is fixed and knowable:

```
28 layers x (1024 key dims + 1024 value dims) x 2 bytes (fp16)
  = 114,688 bytes = 112 KiB per token
```

So context size is a direct RAM bill:

| `-c` | KV cache | Model + compute | Total |
| --- | --- | --- | --- |
| 4096 | 448 MiB | ~1.08 GiB | **~1.5 GiB** |
| 40960 (the default!) | **4.4 GiB** | ~1.08 GiB | **~5.5 GiB** |

`llama-cli`'s default is `-c 0`, which means "use whatever the model was
trained with" — here 40,960. Verified:

```
llama_context: n_ctx = 40960
```

That asks for about 5.5 GiB on a machine with roughly 4 GiB free, which is
precisely the swap-thrashing scenario to avoid. `-c 4096` is therefore not a
tuning preference, it is the flag that keeps the thing alive. 4096 tokens is
about 3,000 words of conversation — plenty for terminal chat.

### `-rea off` — turn off thinking

Qwen3 is a **reasoning model**. By default it writes a hidden `<think>` block
working through the problem before answering. On fast hardware that is a
quality win. At 7 tokens per second, a few hundred tokens of thinking is close
to a minute of staring at a blank terminal before the answer starts.

`--reasoning off` (`-rea off`) disables it via the chat template. Confirmed:

```
> What is the capital of Japan? One sentence.
The capital of Japan is Tokyo.
[ Prompt: 7.9 t/s | Generation: 8.0 t/s ]
```

Straight to the answer. Because llama.cpp lets later arguments win, and the
script passes `"$@"` last, thinking can be restored for one run with
`ai -rea on`.

---

## 7. How it is wired into NixOS

### The package was already there

`llama-cpp` turned out to be installed on this host already. In
`modules/packages.nix` it sits in `toolsExtraPackages`:

```nix
  # Split out of toolsPackages so a light host can keep the everyday CLI set
  # without these: heavy (llama-cpp, ffmpeg), single-purpose, or a tray app
  toolsExtraPackages = with pkgs; [
    ...
    llama-cpp
  ];
```

That list is gated on `workstation.baseline.packages.toolsExtra`, which
`modules/profiles/workstation.nix` defaults to `true`. tomato enables the
workstation profile and does not opt out, so it gets the package. (`potato`
sets `toolsExtra = false`, which is why `ai` belongs on tomato rather than in
the shared module.)

So **no package change was needed at all** — only a launcher.

### The launcher

Added to `environment.systemPackages` in
`devices/laptop/tomato/default.nix`:

```nix
  (writeShellScriptBin "ai" ''
    exec ${llama-cpp}/bin/llama-cli \
      -hf unsloth/Qwen3-1.7B-GGUF:Q4_K_M \
      -c 4096 \
      -rea off \
      "$@"
  '')
```

`writeShellScriptBin` is a nixpkgs helper that builds a tiny derivation
containing one executable shell script and puts it on `PATH`. The generated
file is literally:

```bash
#!/nix/store/...-bash-5.3p15/bin/bash
exec /nix/store/0wcm8r7hr02vj7w4l3dlpyrhzsknf5mi-llama-cpp-0.6.0/bin/llama-cli \
  -hf unsloth/Qwen3-1.7B-GGUF:Q4_K_M -c 4096 -rea off "$@"
```

Three details worth noting:

- **`${llama-cpp}/bin/llama-cli`** is an absolute Nix store path baked in at
  build time, so `ai` cannot break because of `PATH` ordering, and Nix knows
  the script depends on llama-cpp.
- **`exec`** replaces the shell process instead of leaving it waiting around as
  a parent. One fewer process, and Ctrl-C goes straight to llama.cpp.
- **`"$@"` last** forwards any extra arguments *after* the defaults, so they
  override them.

### Why a script rather than a shell alias

A `shellAliases` entry in `home/zsh.nix` was the other option, and was
rejected: that file is shared by every host, and `potato` has no `llama-cpp`,
so the alias would be broken there. A package in tomato's own
`systemPackages` is host-scoped, works in any shell and from any launcher, and
touches nothing else.

---

## 8. Using it

```console
$ ai                                  # interactive chat, Ctrl-C or /exit to quit
$ ai -p "explain mmap in two lines"   # one-shot-ish, still interactive
$ ai -st -p "what is NixOS?"          # single turn, then exit
$ ai -rea on                          # re-enable the thinking block
$ ai -c 8192                          # bigger context, costs ~900 MiB of KV cache
```

Inside the chat, llama.cpp offers `/exit`, `/regen`, `/clear`,
`/read <file>` and `/glob <pattern>`. The last two are genuinely useful: they
pull a text file into the conversation without leaving the terminal.

After each reply it prints its own speedometer:

```
[ Prompt: 11.3 t/s | Generation: 6.2 t/s ]
```

### Where things live

| Thing | Path |
| --- | --- |
| Model file (~1 GiB) | `~/.cache/huggingface/hub/models--unsloth--Qwen3-1.7B-GGUF/` |
| The `llama-cli` binary | `/run/current-system/sw/bin/llama-cli` |
| The `ai` launcher | `/run/current-system/sw/bin/ai` |
| Config | `devices/laptop/tomato/default.nix` |

The model is downloaded on first run and reused after that. It also works with
no network — tested with the network blackholed, llama.cpp falls back to the
cached file rather than failing, so `ai` works on a train.

---

## 9. If it ever feels too slow or too heavy

- **Check swap first.** `free -h` before and while a model runs. If swap is
  climbing while generating, the model is too big — drop a size. (It did not
  here: swap actually fell slightly during the final test.)
- **Close a browser before a long session.** The biggest single lever on this
  machine is how much RAM something else is holding.
- **Smaller still:** `unsloth/Qwen3-0.6B-GGUF:Q4_K_M` is about 400 MB and will
  roughly double the speed, at a real cost in quality.
- **Don't raise `-c` casually.** Every 4096 tokens of context is another
  448 MiB.
- **Don't revisit the GPU** unless the hardware changes. The limits measured
  above are architectural, not driver bugs that might get fixed.

---

## 10. Summary

| | |
| --- | --- |
| **Model** | Qwen3 1.7B, Q4_K_M quantization (1.03 GiB) |
| **Backend** | CPU (AVX2 / `libggml-cpu-haswell.so`), 4 threads |
| **Speed** | ~6-9 tokens/s generation, ~12-42 tokens/s prompt |
| **RAM while running** | ~1.5 GiB |
| **Command** | `ai` |
| **Rejected** | Vulkan/Vega 8 (slower), Qwen3 4B (3.3 t/s), Ollama, Docker, web UI |
