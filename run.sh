#!/bin/bash
source "$(dirname "$(readlink -f "$0")")/env.sh"
mode=$1; shift
case "$mode" in
  shaders|warm|play) ;;
  *) echo "usage: run.sh shaders|warm|play [VAR=value...]"; exit 1;;
esac
if [ ! -d "${GAME:-}" ]; then echo "no game: write GAME=/path/to/your/dump in $root/run.conf"; exit 1; fi
if [ -z "${EXE:-}" ]; then
  if [ -f "$root/target/x86_64-pc-windows-msvc/release/victory.exe" ]; then
    exe="$root/target/x86_64-pc-windows-msvc/release/victory.exe"
  else
    exe="$root/target/x86_64-pc-windows-msvc/diag/victory.exe"
  fi
else
  exe="$EXE"
fi
if [ ! -f "$exe" ] || [ ! -f "$VK_DRIVER_FILES" ]; then echo "not built yet: run $root/setup.sh"; exit 1; fi
for dev in /sys/bus/pci/devices/*; do
  if [ "$(cat "$dev/vendor")" = 0x1002 ] && [[ $(cat "$dev/class") = 0x03* ]]; then
    echo on | sudo -n tee "$dev/power/control" >/dev/null 2>&1
  fi
done
for k in $(env | grep -o '^VICTORY_[A-Z0-9_]*'); do unset "$k"; done
export VICTORY_BVH_BUILDER=1 VICTORY_BVH_IN_PLACE=1
mkdir -p "$state/cache" "$state/data" "$state/run" "$state/mesa-cache" "$state/vkd3d-cache"
export WINEDLLOVERRIDES='mmdevapi=b;d3d12,d3d12core,dxgi=n;d3dcompiler_47=n,b;winemenubuilder.exe=d'
export VICTORY_GAME_DIR=$(win "$GAME") VICTORY_CACHE_DIR=$(win "$state/cache") VICTORY_DATA_DIR=$(win "$state/data")
export VICTORY_DXC=$(win "$root/deps/dxc") VICTORY_DXIL=$(win "$root/deps/dxc/dxil.dll")
if [ -f "$root/deps/fsr4/amd_fidelityfx_upscaler_dx12.dll" ]; then
  export VICTORY_FIDELITYFX_DIR=$(win "$root/deps/fsr4") FSR4_UPGRADE=1
fi
export DISABLE_LSFGVK=1
unset MLFG_UPGRADE FSR_FG_WATERMARK || true
export RADV_PERFTEST="${RADV_PERFTEST:+$RADV_PERFTEST,}nosam"
if [ "${MUTE:-0}" = 1 ]; then source "$root/tools/mute.sh"; mute; fi
# Re-apply user overrides from run.conf (so VICTORY_* settings in run.conf stick),
# then apply explicit CLI VAR=value arguments on top.
if [ -f "$root/run.conf" ]; then
  set -a
  source "$root/run.conf"
  set +a
fi
for kv in "$@"; do case "$kv" in *=*) export "$kv";; esac; done
if [ "${VICTORY_NATIVE_COMPUTE:-}" = 1 ] && [ -z "${VICTORY_NATIVE_COMPUTE_ONLY:-}" ]; then
  export VICTORY_NATIVE_COMPUTE_ONLY=$(win "$root/config/native-compute.txt")
fi
# What this machine has (MiB): its RAM, and the AMD card's memory and how much
# of it the CPU can reach (all of it with Resizable BAR, 256 without).
ram=$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo)
vram=0 visible=0
for card in /sys/class/drm/card*; do
  [[ $card =~ /card[0-9]+$ ]] || continue
  [ "$(cat "$card/device/vendor" 2>/dev/null)" = 0x1002 ] || continue
  total=$(cat "$card/device/mem_info_vram_total" 2>/dev/null) || continue
  if (( (total >> 20) > vram )); then
    vram=$((total >> 20))
    seen=$(cat "$card/device/mem_info_vis_vram_total" 2>/dev/null) || seen=$total
    visible=$((seen >> 20))
  fi
done
notes=()
# Under 20 GiB of RAM (a 16 GB machine) the defaults below change; a setting in
# run.conf or on the command line always wins.
small=$(( ram < 20480 ))
# The title's memory that is not on the card lives in the driver's GTT, which
# amdgpu caps at half the RAM: a Series X title's 13.5 GiB, less the 4 GiB the
# card takes of it (12 GiB of the card are kept for the host), does not fit
# beside the rest in 16 GB. Series S's 7.6 GiB does.
if [ "$mode" = play ] && [ -z "${CONSOLE:-}" ] && [ -z "${VICTORY_FSR_4K:-}" ] && (( small )); then
  CONSOLE=series-s
  notes+=("$ram MiB of RAM: Series S profile (7.6 GiB of title memory, not 13.5); CONSOLE=series-x for the other")
fi
if [ "$mode" = play ] && (( vram > 0 && visible < 4096 )); then
  notes+=("warning: the CPU reaches $visible of the card's $vram MiB (Resizable BAR off?), so all title memory stays in RAM: turn on Above 4G Decoding and Re-Size BAR in the firmware setup")
fi
# KEEP_FREE: memory left outside this run's cap, for the desktop and for what
# the card driver holds for the title (GTT pages are not charged to the cap).
if [ -z "${KEEP_FREE:-}" ]; then
  if (( ! small )); then
    KEEP_FREE=8192
  else
    KEEP_FREE=$((ram / 4))
    if [ "$mode" = play ]; then
      title=13824
      [ "${CONSOLE:-series-x}" = series-s ] && title=7776
      # The card's share of title memory, as victory-gpu's um.rs works it out.
      room=0
      if (( visible >= 4096 )); then
        room=$((visible - 12288))
        asked=${VICTORY_CARD_ROOM_MB:-}
        if [[ $asked =~ ^[0-9]+$ ]]; then
          room=$((visible - 2048))
          (( ${#asked} <= 9 && 10#$asked < room )) && room=$((10#$asked))
        fi
        (( room < 1024 )) && room=1024
      fi
      outside=$(( (title > room ? title - room : 0) + 1024 ))
      (( outside > KEEP_FREE )) && KEEP_FREE=$outside
      (( KEEP_FREE > 8192 )) && KEEP_FREE=8192
    fi
  fi
fi
avail=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)
kept=$(sudo -n cat /sys/kernel/debug/ttm/page_pool 2>/dev/null | awk '/^total/{for(i=1;i<NF;i++) if($(i+1)=="of"){print int($i/256); exit}}')
avail=$((avail+${kept:-0}))
cap=$((avail-KEEP_FREE))
if (( cap < 2048 )); then
  if [ "$mode" != play ]; then echo "not enough free memory: $avail MiB available, $KEEP_FREE kept free (KEEP_FREE)"; exit 1; fi
  cap=2048
fi
notes+=("machine: $(nproc) threads, $ram MiB RAM, card $vram MiB (CPU reaches $visible); $KEEP_FREE MiB kept free, this run may use $cap MiB")
if [ ! -f /proc/self/fd/1 ]; then
  log=$state/run/$mode-$(date +%Y%m%d-%H%M%S).log
  ln -sfn "$log" "$state/run/last.log"
  exec > >(tee "$log") 2>&1
fi
echo "Runtime: ${PROTON_DIR:-$WINE_BIN} | Binary: $exe"
printf '%s\n' "${notes[@]}"
cd "$root"
case "$mode" in
  shaders) args=(shaders "$(win "$GAME/shaders.rpf")");;
  # Its processes (two thirds of the threads by default) take about 768 MiB
  # each: no more of them than fit under the cap, with 1 GiB for the rest.
  warm)
    jobs=$(( $(nproc) * 2 / 3 ))
    fit=$(( (cap - 1024) / 768 ))
    (( fit < jobs )) && jobs=$fit
    (( jobs < 1 )) && jobs=1
    args=(warm --used --jobs "$jobs");;
  play) args=(run "$(win "$GAME/game_scarlett_master.exe")" --execute --console "${CONSOLE:-series-x}");;
esac
exec systemd-run --user --scope --collect -q --unit "um-$mode-$$" -p "MemoryMax=${cap}M" -p MemorySwapMax=2G -- \
  unshare -rnm --propagation private "$root/tools/play-wine.sh" "$exe" "${args[@]}"
