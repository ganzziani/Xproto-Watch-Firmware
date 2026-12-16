################################################################################
# AVR Watch Firmware Makefile
# Target: ATXMEGA256A3U
# Works with GNU Make on Windows
################################################################################

SHELL := cmd.exe
# The dirs target (mkdir) races with parallel compiles, so keep it serial
.NOTPARALLEL:

# Toolchain paths
AVR_GCC := "C:\Program Files (x86)\Atmel\Studio\7.0\toolchain\avr8\avr8-gnu-toolchain\bin\avr-gcc.exe"
AVR_OBJCOPY := "C:\Program Files (x86)\Atmel\Studio\7.0\toolchain\avr8\avr8-gnu-toolchain\bin\avr-objcopy.exe"
AVR_OBJDUMP := "C:\Program Files (x86)\Atmel\Studio\7.0\toolchain\avr8\avr8-gnu-toolchain\bin\avr-objdump.exe"
AVR_SIZE := "C:\Program Files (x86)\Atmel\Studio\7.0\toolchain\avr8\avr8-gnu-toolchain\bin\avr-size.exe"

# Project settings
MCU := atxmega256a3u
F_CPU := 32000000UL
TARGET := oscilloscope-watch
BUILD_DIR := Debug

# Include paths
INCLUDES := -I"Source" -I"..\Source" -I"C:\Program Files (x86)\Atmel\Studio\7.0\Packs\atmel\XMEGAA_DFP\1.3.146\include"

# Compiler flags: the same set as the Debug configuration of Xprotokey.cproj, which is the
# reference build (Microchip Studio). Keep the two in step, so a `make` image is byte-identical
# to the Studio image and the sizes compare. No -MD -MP: there is no dependency tracking here.
CFLAGS := -x c -funsigned-char -funsigned-bitfields -DF_CPU=$(F_CPU) $(INCLUDES)
CFLAGS += -Os -ffunction-sections -fdata-sections -fpack-struct -fshort-enums -g2 -Wall
CFLAGS += -mmcu=$(MCU) -B "C:\Program Files (x86)\Atmel\Studio\7.0\Packs\atmel\XMEGAA_DFP\1.3.146\gcc\dev\$(MCU)"
CFLAGS += -std=gnu99
# Extra defines from the command line, e.g. make BUILD_DIR=Debug-tf EXTRAFLAGS=-DTESTFIXTURE
CFLAGS += $(EXTRAFLAGS)

# Assembly flags
ASFLAGS := -Wa,-gdwarf2 -x assembler-with-cpp -mmcu=$(MCU)
ASFLAGS += -B "C:\Program Files (x86)\Atmel\Studio\7.0\Packs\atmel\XMEGAA_DFP\1.3.146\gcc\dev\$(MCU)"
ASFLAGS += -I "C:\Program Files (x86)\Atmel\Studio\7.0\Packs\atmel\XMEGAA_DFP\1.3.146\include"
ASFLAGS += -Wa,-g

# Linker flags
LDFLAGS := -mmcu=$(MCU) -B "C:\Program Files (x86)\Atmel\Studio\7.0\Packs\atmel\XMEGAA_DFP\1.3.146\gcc\dev\$(MCU)"
LDFLAGS += -Wl,-Map="$(TARGET).map" -Wl,--start-group -Wl,--end-group -Wl,--gc-sections
LDFLAGS += -Wl,-section-start=.progmem_far=0x10000 -mrelax -mrmw

# Source files, in the order of the <Compile> items in Xprotokey.cproj. The link order is the
# Studio link order: with -mrelax a different order moves code and changes the size (by 14 bytes
# on 2026-11-27), so keep this list in the same order as the project file.
SRCS := Source/asmutil.S Source/avrmax_48.c Source/awg.c Source/bitmaps.c Source/chess.c
SRCS += Source/config.c Source/data.c Source/display.c Source/ffft.S Source/interface.c
SRCS += Source/logic.c Source/LS013B7DH03.c Source/main.c Source/moon.c Source/mso.c
SRCS += Source/qix.c Source/snake.c Source/strings.c Source/time.c
SRCS += Source/usb/Descriptors.c Source/usb/usb_xmega.c Source/utils.c

# Object files (same order)
OBJS := $(patsubst Source/%.S,$(BUILD_DIR)/%.o,$(patsubst Source/%.c,$(BUILD_DIR)/%.o,$(SRCS)))

# Default target
all: dirs $(BUILD_DIR)/$(TARGET).elf
	@echo Generating output files...
	$(AVR_OBJCOPY) -O ihex -R .eeprom -R .fuse -R .lock -R .signature -R .user_signatures "$(BUILD_DIR)/$(TARGET).elf" "$(BUILD_DIR)/$(TARGET).hex"
	$(AVR_OBJCOPY) -j .eeprom --set-section-flags=.eeprom=alloc,load --change-section-lma .eeprom=0 --no-change-warnings -O ihex "$(BUILD_DIR)/$(TARGET).elf" "$(BUILD_DIR)/$(TARGET).eep"
	$(AVR_OBJDUMP) -h -S "$(BUILD_DIR)/$(TARGET).elf" > "$(BUILD_DIR)/$(TARGET).lss"
	$(AVR_OBJCOPY) -O srec -R .eeprom -R .fuse -R .lock -R .signature -R .user_signatures "$(BUILD_DIR)/$(TARGET).elf" "$(BUILD_DIR)/$(TARGET).srec"
	@echo Size Report:
	$(AVR_SIZE) -C --mcu=$(MCU) "$(BUILD_DIR)/$(TARGET).elf"
	@echo Build Complete!

# Create all necessary directories
dirs:
	@if not exist $(BUILD_DIR) mkdir $(BUILD_DIR)
	@if not exist $(BUILD_DIR)\usb mkdir $(BUILD_DIR)\usb

# Compile C files
$(BUILD_DIR)/%.o: Source/%.c | dirs
	@echo Compiling: $<
	$(AVR_GCC) $(CFLAGS) -c $< -o $@

# Compile Assembly files
$(BUILD_DIR)/%.o: Source/%.S | dirs
	@echo Assembling: $<
	$(AVR_GCC) $(ASFLAGS) -c $< -o $@

# Link
$(BUILD_DIR)/$(TARGET).elf: $(OBJS)
	@echo Linking: $(TARGET).elf
	$(AVR_GCC) -o $@ $(OBJS) $(LDFLAGS)

# Clean
clean:
	@if exist $(BUILD_DIR) rmdir /S /Q $(BUILD_DIR)
	@echo Clean Complete!

# Size report
size:
	$(AVR_SIZE) -C --mcu=$(MCU) "$(BUILD_DIR)/$(TARGET).elf"

.PHONY: all dirs clean size