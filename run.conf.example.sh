# Settings for setup.sh, build.sh and run.sh. Not a script to run: copy it to
# run.conf (git-ignored) and edit that copy:
#
#   cp run.conf.example.sh run.conf
#
# run.conf is read by bash. One line per setting, no spaces around '='; a line
# starting with '#' is off. Any setting can also be given for a single run
# after the mode, which wins over this file:  ./run.sh play VICTORY_OUTPUT=1920x1080
#
# Tuned for an Intel Core i5-14400F, an AMD Radeon RX 9060 XT and 16 GB of
# DDR5 in one channel. See README.md for why each choice is made.

# Required: the folder of your own dump of the game, the one that holds
# game_scarlett_master.exe, shaders.rpf and the rest of the package.
GAME=/path/to/your/dump

# Ray tracing off. The title's ray-traced indirect light costs about a third of
# the frame rate; without it VIctory's stand-in keeps rooms lit. 1 to turn it on.
VICTORY_BVH_BUILDER=0

# Output size: the title renders at 2/3 of it and upscales. One of 1920x1080,
# 2560x1440 (the default when unset), 3840x2160, 1664x936, 1280x720. Use your
# monitor's size; 1920x1080 is the faster choice on this card.
#VICTORY_OUTPUT=1920x1080

# Borderless full screen (VICTORY_FULLSCREEN_RES=WxH if not the screen's size).
#VICTORY_FULLSCREEN=1

# Console profile. With less than 20 GiB of RAM, run.sh picks series-s by itself
# (7.6 GiB of title memory instead of 13.5, which does not fit in 16 GB).
#CONSOLE=series-x

# Skip the title's logo and intro movies (=all: the looping menu backgrounds
# too, which then stay dark).
#VICTORY_SKIP_BINK=1

# Experiment, 16 GB card only: how much of the card title memory may use, in
# MiB (default 4096 there: the card's size less 12 GiB kept for the host).
# More of it on the card means less of it in RAM and over the PCIe bus, but
# less room for the host's textures, which then lose their sharpest levels
# sooner. Never set it on an 8 GB card.
#VICTORY_CARD_ROOM_MB=6144

# The game's frame-critical threads are pinned to the P-cores; 0 to let the
# system place them anywhere (if you ever see worse frame times with it).
#VICTORY_PIN_FAST_CORES=0

# Memory kept free outside the game's cap, in MiB. run.sh works it out from the
# RAM, the card and the profile and prints it; set it only to override that.
#KEEP_FREE=4096

# Build for the processor building it (default native: Raptor Lake here).
# x86-64-v3 makes a victory.exe that runs on any AVX2 processor.
#TARGET_CPU=native

# Wine or Proton: run.sh looks for Proton-CachyOS, GE-Proton and Steam's Proton
# first, then uses the system Wine. Name one (the folder that holds files/bin/wine;
# the path below is only an example), or force the system Wine:
#PROTON=$HOME/.local/share/Steam/compatibilitytools.d/GE-Proton10-25
#USE_SYSTEM_WINE=1

# No sound.
#MUTE=1
