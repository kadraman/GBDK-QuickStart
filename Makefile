#
# GBDK QuickStart Template
# Builds a GameBoy Color ROM using GBDK-2020
#

# Clear environment variables that can interfere with the GBDK toolchain on Windows
INCLUDE :=
LIB :=
CPATH :=
export INCLUDE LIB CPATH

# Emulicious executable (can be overridden via env or CLI).
# EMULICIOUS_HOME may point to the directory containing Emulicious.exe
# (Windows) or Emulicious.jar (Linux/macOS). EMULICIOUS overrides it.
# Without EMULICIOUS_HOME, Unix-like systems prefer a system Emulicious
# binary, then a local Emulicious.jar, before falling back to Emulicious.
ifeq ($(OS),Windows_NT)
EMULICIOUS ?= $(if $(EMULICIOUS_HOME),$(EMULICIOUS_HOME)/Emulicious.exe,Emulicious.exe)
else ifneq ($(EMULICIOUS_HOME),)
EMULICIOUS ?= java -jar $(EMULICIOUS_HOME)/Emulicious.jar
else
EMULICIOUS ?= $(shell (command -v Emulicious >/dev/null 2>&1 && echo Emulicious) || \
				(command -v emulicious >/dev/null 2>&1 && echo emulicious) || \
				(test -f Emulicious.jar && echo "java -jar Emulicious.jar") || \
				echo Emulicious)
endif

# Detect python command: prefer `python3`, fall back to `python`.
# Allow users to override by setting `PYTHON` in the environment or CLI: `make PYTHON=python3`.
PYTHON ?= $(shell (command -v python3 >/dev/null 2>&1 && echo python3) || \
			(command -v python >/dev/null 2>&1 && echo python) || \
			echo python)

ifndef GBDK_HOME
    GBDK_HOME = $(HOME)/gbdk
endif

LCC         = $(GBDK_HOME)/bin/lcc
PNG2ASSET   = $(GBDK_HOME)/bin/png2asset
ROMUSAGE    = $(GBDK_HOME)/bin/romusage

PROJECTNAME = quickstart
SRCDIR      = src
OBJDIR      = obj
RESDIR      = res

# GBC + MBC + Autobanking related flags:
# -Wl-yt0x1B      Set cartridge type to 0x1B (MBC5 with RAM and battery)
# -Wm-yc          Enable Game Boy Color (CGB) mode
# -Wl-j           Produce joined/contiguous ROM output (final build)
# -Wl-yoA         Enable automatic bank area sizing (linker adjusts based on usage)
# -Wm-ya4         Autobanking allocator heuristic parameter (balance bank filling)
# -autobank       Enable automatic bank assignment by linker
# -Wb-ext=.rel    Use .rel extension for bank/relocation files
# -Wb-v           Verbose banker output (show bank assignments)
LCCFLAGS    = -Wl-yt0x1B -Wm-yc -Wl-j -Wl-yoA -Wm-ya4 -autobank -Wb-ext=.rel -Wb-v

BINS        = $(OBJDIR)/$(PROJECTNAME).gbc

# Source directories (split library vs game-specific folders)
SRCDIRS     = $(SRCDIR)/lib/src $(SRCDIR)/game $(SRCDIR)/game/states $(SRCDIR)/game/sprites
SRCSRC      = $(foreach d,$(SRCDIRS),$(wildcard $(d)/*.c))
RESSRC      = $(wildcard $(RESDIR)/*.c)
ALLSRC      = $(SRCSRC) $(RESSRC)
OBJS        = $(patsubst $(SRCDIR)/%.c,$(OBJDIR)/%.o,$(SRCSRC)) \
			  $(patsubst $(RESDIR)/%.c,$(OBJDIR)/%.o,$(RESSRC))

# All object directories needed for the object files (unique)
DIRS        = $(sort $(dir $(OBJS)))

# Include search paths for lcc
INCLUDES    = -I$(SRCDIR)/lib/include -I$(SRCDIR)/game -I$(SRCDIR)/game/states -I$(SRCDIR)/game/sprites -I$(RESDIR)

PNG_ASSETS  = $(RESDIR)/background.png $(RESDIR)/font.png $(RESDIR)/player.png $(RESDIR)/enemy.png \
              $(RESDIR)/bg_title.png $(RESDIR)/bg_gameover.png $(RESDIR)/bg_win.png

# Generated asset basenames (without extensions) - used for clean-generated target
GENERATED_ASSETS = bg_gameplay bg_title bg_gameover bg_win font player enemy

.PHONY: all generate convert clean clean-generated clean-all run romusage

all: prepare $(BINS)

# Generate PNG assets + C/H source files using Python scripts (no GBDK needed).
# Requires: pip install pillow
generate:
	$(PYTHON) tools/generate_assets.py

# Convert PNG assets to GBDK-compatible C source files using png2asset.
convert:
	$(PNG2ASSET) $(RESDIR)/background.png  -c $(RESDIR)/background.c  -map -bpp 2 -max_palettes 2
	$(PNG2ASSET) $(RESDIR)/bg_title.png    -c $(RESDIR)/bg_title.c    -map -bpp 2 -max_palettes 2
	$(PNG2ASSET) $(RESDIR)/bg_gameover.png -c $(RESDIR)/bg_gameover.c -map -bpp 2 -max_palettes 2
	$(PNG2ASSET) $(RESDIR)/bg_win.png      -c $(RESDIR)/bg_win.c      -map -bpp 2 -max_palettes 2
	$(PNG2ASSET) $(RESDIR)/font.png        -c $(RESDIR)/font.c        -map -bpp 2 -max_palettes 1
	$(PNG2ASSET) $(RESDIR)/player.png      -c $(RESDIR)/player.c           -bpp 2 -max_palettes 1 -spr8x16 -sw 8 -sh 16
	$(PNG2ASSET) $(RESDIR)/enemy.png       -c $(RESDIR)/enemy.c            -bpp 2 -max_palettes 1 -spr8x8  -sw 8 -sh 8

$(OBJDIR):
	mkdir -p $(OBJDIR) $(DIRS)

# All header files – any change to a header forces recompilation of every .o
# that could include it, avoiding stale objects due to changed defines.
HEADERS     = $(wildcard $(SRCDIR)/lib/include/*.h) \
              $(wildcard $(SRCDIR)/game/*.h) \
              $(wildcard $(SRCDIR)/game/states/*.h) \
              $(wildcard $(SRCDIR)/game/sprites/*.h) \
              $(wildcard $(RESDIR)/*.h)

$(OBJDIR)/%.o: $(SRCDIR)/%.c $(HEADERS) | $(OBJDIR)
	$(LCC) $(LCCFLAGS) $(INCLUDES) -c -o $@ $<

$(OBJDIR)/%.o: $(RESDIR)/%.c $(HEADERS) | $(OBJDIR)
	$(LCC) $(LCCFLAGS) -c -o $@ $<

$(BINS): $(OBJS)
	$(LCC) $(LCCFLAGS) -o $@ $(OBJS)

prepare:
	mkdir -p $(OBJDIR) $(DIRS)

run: $(BINS)
ifeq ($(OS),Windows_NT)
	powershell -NoProfile -Command Start-Process -FilePath "$(EMULICIOUS)" -ArgumentList "$(BINS)"
else
	$(EMULICIOUS) "$(BINS)" &
endif

romusage: $(BINS)
	$(ROMUSAGE) $(BINS)

clean:
	rm -rf $(OBJDIR)

clean-generated:
	# Remove generated asset sources in res/ (backgrounds, fonts, sprites)
	rm -f $(addprefix $(RESDIR)/,$(addsuffix .*,$(GENERATED_ASSETS)))

clean-all: clean clean-generated
