# VIctory xmem

[VIctory](https://github.com/Marvisak/VIctory) on Linux with an AMD card.
A patched RADV maps the title's memory straight into the GPU, the way the
console shares it, so nothing is copied back and forth every frame.

No game files in here. Bring your own dump.

This fork is tuned for one machine: an **Intel Core i5-14400F**, an **AMD
Radeon RX 9060 XT** and **16 GB of DDR5 in one channel**. It still runs on
other AMD machines; what is tuned, and why, is in
[What this fork tunes](#what-this-fork-tunes).

## Status

Upstream, 2026-11-27: about 44 fps at 1080p (Series X profile, ray tracing
off) on the one machine tested: Ryzen 9 5950X, 32 GB, RX 9070 XT, Arch,
Wine 11.22. The tuning for the i5-14400F / RX 9060 XT / 16 GB machine has not
been measured on that machine yet.

## What you need

- An AMD Radeon graphics card, with Resizable BAR turned on (step 1).
- A processor with AVX2 (the i5-14400F has it).
- 16 GB of RAM at least. The Series X profile wants 32 GB; with less than
  20 GiB, `run.sh` uses the Series S profile ([why](#what-this-fork-tunes)).
- A current Linux. The scripts are developed on **Arch Linux / CachyOS**. The
  build needs MinGW-w64 12 or newer, so Ubuntu 24.04, Linux Mint 22 and
  Pop!_OS 24.04 (MinGW-w64 11) cannot build it.
- About 20 GB of free disk space, and an internet connection for step 6.
- Your own dump of the game: one folder holding `game_scarlett_master.exe`,
  `shaders.rpf`, `MicrosoftGame.config` and every other file of the package.

## Step by step

### 1. Turn on Resizable BAR

Without it the CPU reaches only 256 MiB of the card, so all of the game's
memory stays in RAM, which 16 GB cannot hold. In your firmware setup (Del or
F2 while the PC starts; the names vary by board maker):

- **Above 4G Decoding**: Enabled
- **Re-Size BAR Support**: Enabled (or Auto)
- **CSM**: Disabled (Resizable BAR needs UEFI boot)

Back in Linux, these two numbers must be the same (the card's memory, and how
much of it the CPU reaches):

```bash
cat /sys/class/drm/card?/device/mem_info_vram_total /sys/class/drm/card?/device/mem_info_vis_vram_total 2>/dev/null
```

### 2. Install the tools

On Arch Linux or CachyOS:

```bash
sudo pacman -S --needed base-devel git curl unzip xz python ninja glslang clang lld llvm mingw-w64-gcc rustup wine libdrm wayland wayland-protocols libx11 libxext libxrandr libxshmfence libxxf86vm libxcb expat zstd elfutils systemd-libs libdisplay-info
```

If pacman cannot find `wine`, enable the `[multilib]` repository (uncomment
its two lines in `/etc/pacman.conf`) and run the command again. The `wine`
package also brings `widl`, which the build needs.

On another distribution, install the same tools under its names: `./setup.sh`
names every command it cannot find, and a library missing for the Mesa build
shows in its log as `Dependency "<name>" not found`. (Debian-based systems
ship `widl` as `widl-stable`, in `wine64-tools`, or as
`x86_64-w64-mingw32-widl`, in `mingw-w64-tools`; either one works.)

Steam is optional: if Proton (Proton-CachyOS, GE-Proton or Steam's own) is
installed, the scripts use it; otherwise they use the `wine` above.

### 3. Compressed swap (recommended with 16 GB)

A swap area compressed in RAM keeps a full memory from closing the game. If
`swapon --show` already lists `/dev/zram0` (CachyOS and Fedora set it up by
default), skip this. Otherwise, on Arch:

```bash
sudo pacman -S --needed zram-generator
```

```bash
printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\n' | sudo tee /etc/systemd/zram-generator.conf
```

Reboot, then check that `swapon --show` lists `/dev/zram0`.

### 4. Get this repository

```bash
git clone https://github.com/tzimot/VIctory-xmem-tzimot.git
```

```bash
cd VIctory-xmem-tzimot
```

Run every command below from this folder.

### 5. Point it at your dump

```bash
cp run.conf.example.sh run.conf
```

Open `run.conf` in any text editor and change the `GAME=` line to the full
path of your dump's folder, for example `GAME=/home/you/Games/dump` (no
spaces around `=`; if the path has spaces, put it in quotes). The other
settings in the file are already tuned for the machine above; each one has a
comment. `run.conf` stays on your PC (git ignores it).

### 6. Build everything

```bash
rustup toolchain install
```

```bash
./setup.sh
```

`rustup toolchain install` installs the Rust version and Windows target this
repository asks for (`rust-toolchain.toml`). `./setup.sh` then fetches,
patches and builds Mesa (the patched RADV driver), vkd3d-proton, a wineserver
for your Wine (skipped with Proton), the Windows SDK and `victory.exe`, and
creates the Wine prefix in `local/prefix`. The first run takes a while. Run
it again at any time: it redoes only what changed. When a step fails, it
prints the end of its log (`deps/<step>.log`); fix what it names and run
`./setup.sh` again.

### 7. Translate the shaders

```bash
./run.sh shaders
```

Translates every shader in `shaders.rpf` into the cache: a few minutes, once
(again after an update that changes the translator).

### 8. Play

```bash
./run.sh play
```

The first time, every pipeline is prepared before the game opens: several
minutes and about 6 GiB of cache. If you stop it, run `./run.sh play` again
and it carries on. From then on the game starts directly.

The first lines say what `run.sh` found and chose, for example:

```text
15800 MiB of RAM: Series S profile (7.6 GiB of title memory, not 13.5); CONSOLE=series-x for the other
machine: 16 threads, 15800 MiB RAM, card 16368 MiB (CPU reaches 16368); 4720 MiB kept free, this run may use 8280 MiB
```

The card's size and "CPU reaches" must match (step 1).

Keyboard and mouse follow a GTA V-style PC layout; every key is listed in
`config/native-keys.default.txt`. Saves, caches and logs stay in `local/`;
the log of the latest run is `local/run/last.log`.

## Settings

Put them in `run.conf`, or after the mode for one run
(`./run.sh play VICTORY_OUTPUT=1920x1080`), which wins over `run.conf`.

| Setting | Effect |
|---------|--------|
| `CONSOLE=series-x` | Series X profile. Default: `series-s` with less than 20 GiB of RAM, else `series-x` |
| `CONSOLE=series-s` | Series S profile |
| `VICTORY_OUTPUT=1920x1080` | Output size (default 2560x1440); the title renders at 2/3 of it |
| `VICTORY_FULLSCREEN=1` | Borderless full screen |
| `VICTORY_FULLSCREEN_RES=2560x1440` | Its size, if not the screen's |
| `VICTORY_BVH_BUILDER=0` | No ray tracing (`run.sh` turns it on unless told; `run.conf.example.sh` says 0) |
| `VICTORY_BVH_HARDWARE=0` | Ray tracing without the card's own node test |
| `VICTORY_PAGES=0` | Title memory stays where it starts, RAM or card |
| `VICTORY_CARD_ROOM_MB=6144` | Experiment: MiB of the card title memory may use (default: the card's size less 12 GiB, at least 1 GiB) |
| `VICTORY_PIN_FAST_CORES=0` | Frame-critical threads not pinned to the P-cores (Intel hybrid processors under Wine) |
| `VICTORY_FSR_4K=performance` | FSR 4 to 4K, after `./setup.sh fsr4` (Series X profile only) |
| `VICTORY_SKIP_BINK=1` | Skip the title's movies that play once (logos, intro); `all` skips the looping menu backgrounds too (they stay dark). Off by default |
| `KEEP_FREE=4096` | MiB kept outside the game's memory cap (default: worked out from the RAM, the card and the profile) |
| `TARGET_CPU=x86-64-v3` | Build a `victory.exe` that runs on any AVX2 processor, not only this one (then `./setup.sh victory`) |
| `MUTE=1` | No sound |

## What this fork tunes

**Memory, for 16 GB.** The part of the game's memory that is not on the card
lives in the GPU driver's memory (GTT), which amdgpu limits to half of the RAM
(about 7.7 GiB on 16 GB) and which `run.sh`'s cap on the game does not count.
Upstream kept a fixed 8 GiB outside that cap, sized for 32 GB; on 16 GB it
left the game about 5 GiB at best. Now, with less than 20 GiB of RAM, `run.sh`:

- picks the Series S profile: 7.6 GiB of title memory. Series X has 13.5 GiB,
  of which a 16 GB card takes 4: the other 9.5 do not fit in the driver's
  7.7;
- keeps free what the title's memory off the card needs, worked out from the
  profile and the card: about 4.6 GiB with a 16 GB RX 9060 XT, 7.6 GiB with the
  8 GB one, and it warns when Resizable BAR is off;
- in `./run.sh warm`, starts no more pipeline processes than fit in memory.

With 20 GiB or more, the profile and the memory figures are as upstream had
them.

**P-cores.** The i5-14400F has 6 fast P-cores (12 threads) and 4 slower
E-cores. The code asks Windows to keep its frame-critical threads (command
submission, relay, heap sync and their helpers) on the fast cores with
`SetThreadSelectedCpuSets`, which Wine (to 11.23 at least) accepts and then
ignores. Under Wine those threads now get a thread affinity of the P-cores,
which Wine does pass on to Linux; the game's own threads keep all 16. Windows
behaves as before. `VICTORY_PIN_FAST_CORES=0` turns it off.

**Compiler target.** `victory.exe` is built for the processor that builds it
(`-C target-cpu=native`: Raptor Lake on the i5-14400F) rather than for any
AVX2 processor (`TARGET_CPU=x86-64-v3` for that).

**Ray tracing off** in `run.conf.example.sh`: upstream puts the cost of the
title's ray-traced indirect light at about a third of the frame rate, and
VIctory's stand-in light keeps rooms lit without it.

**Card room experiment.** `VICTORY_CARD_ROOM_MB` lets more of the game's
memory sit on a 16 GB card instead of in single-channel RAM, at the cost of
room for the host's textures. Off unless set; try `6144` and compare.

### Optional: let Wine apply thread priorities

The code gives its threads priorities (pipeline compilers lowest, command
submission above normal, the whole game above other programs). Wine passes
them on to Linux only when it may raise priorities, which a normal user may
not by default, so they do nothing. To allow it (for every program you start;
delete the file to undo):

```bash
echo "$USER hard nice -11" | sudo tee /etc/security/limits.d/99-wine-priorities.conf
```

Log out and back in; `ulimit -He` then prints `31`.

## Troubleshooting

| Message | What to do |
|---------|------------|
| `install first: ...` | Install those tools (step 2) |
| `no game: write GAME=...` | Set `GAME=` in `run.conf` to your dump's folder (step 5) |
| `not built yet: run .../setup.sh` | Run `./setup.sh` (step 6) |
| `not enough free memory: ...` | Close other programs (a browser takes gigabytes), or lower `KEEP_FREE` |
| `warning: the CPU reaches 256 of the card's ...` | Resizable BAR is off (step 1) |
| `deps/<name> has changes the patch does not` | You edited a dependency: keep it with `tools/patch.sh <name>` |

If the game closes by itself while playing, it most often ran out of memory:
close other programs, check the swap (step 3), keep the Series S profile and
ray tracing off. `local/run/last.log` has the details.

To update: `git pull`, then `./setup.sh` and `./run.sh shaders`.

## Patches

`patches/` holds what changes in Mesa, vkd3d-proton and Wine
(`<name>.<submodule>.patch`: in a submodule of it). Edit under
`deps/<name>`, rebuild with `./setup.sh <name>`, save with
`tools/patch.sh <name>`.

## Credits

[VIctory](https://github.com/Marvisak/VIctory) by Marvisak and contributors,
through [avatarmanz](https://github.com/avatarmanz/VIctory-7900XTX),
[fxceless](https://github.com/fxceless/victory-fork),
[DexNom](https://github.com/DexNom/VIctory),
[Belobug](https://github.com/Belobug/VIctory-Belobug-AMD),
[FQY55kai](https://github.com/FQY55kai/ZJOU-VICTORY),
[myokex](https://github.com/myokex/victory-amd),
[triippywhale](https://github.com/triippywhale/VIctory-7900XTX),
[trustno1-coder](https://github.com/trustno1-coder/VIctory-NVIDIA),
[PastiiJay](https://github.com/PastiiJay/klbf-lab), Geckomacabre,
cxy0072019-sketch and [gassy](https://codeberg.org/erry/coasting/src/branch/sex) for being a larper

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
