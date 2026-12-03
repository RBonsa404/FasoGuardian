# Logiciel du bracelet pour la carte V1 (STM32U585CIT). « make » produit build/fasoguardian.{elf,hex,bin}.
# Chaîne : arm-none-eabi-gcc (voir firmware/outils/Dockerfile.arm). Bibliothèques tierces : ./dependances.sh.
# Notre code (noyau et port) est compilé sans aucune alerte tolérée ; le code de ST, de FreeRTOS et de micro-ecc
# garde ses propres réglages.
VERSION ?= 1.0.0
PREFIXE ?= arm-none-eabi-
CC := $(PREFIXE)gcc
OBJCOPY := $(PREFIXE)objcopy
SIZE := $(PREFIXE)size

T := tiers
NOYAU := ../../noyau
SORTIE := build

CIBLE := -mcpu=cortex-m33 -mthumb -mfpu=fpv5-sp-d16 -mfloat-abi=hard
DEFINITIONS := -DSTM32U585xx -DUSE_HAL_DRIVER -DFG_VERSION=\"$(VERSION)\" \
  -DuECC_SUPPORTS_secp160r1=0 -DuECC_SUPPORTS_secp192r1=0 -DuECC_SUPPORTS_secp224r1=0 -DuECC_SUPPORTS_secp256k1=0 \
  -DuECC_SUPPORTS_secp256r1=1 -DuECC_SUPPORT_COMPRESSED_POINT=0
INCLUSIONS := -I. -I$(NOYAU) -I$(T)/hal/Inc -I$(T)/cmsis-device/Include -I$(T)/cmsis-core/Include \
  -I$(T)/freertos/include -I$(T)/freertos/portable/GCC/ARM_CM33_NTZ/non_secure -I$(T)/micro-ecc
COMMUN := $(CIBLE) $(DEFINITIONS) $(INCLUSIONS) -std=gnu11 -Os -g3 -ffunction-sections -fdata-sections
STRICT := -Wall -Wextra -Wshadow -Werror -Wno-unused-parameter
TIERS_CFLAGS := -w

NOS_SOURCES := $(wildcard *.c) $(NOYAU)/fg_codage.c $(NOYAU)/fg_messages.c $(NOYAU)/fg_commandes.c $(NOYAU)/fg_ota.c \
  $(NOYAU)/fg_bracelet.c
HAL := hal cortex rcc rcc_ex gpio dma dma_ex exti flash flash_ex pwr pwr_ex uart uart_ex i2c i2c_ex tsc rng rng_ex iwdg \
  tim tim_ex icache
TIERS_SOURCES := $(foreach m,$(HAL),$(T)/hal/Src/stm32u5xx_$(if $(filter hal,$(m)),hal,hal_$(m)).c) \
  $(T)/hal/Src/stm32u5xx_hal_timebase_tim_template.c \
  $(T)/cmsis-device/Source/Templates/system_stm32u5xx.c \
  $(T)/freertos/tasks.c $(T)/freertos/queue.c $(T)/freertos/list.c \
  $(T)/freertos/portable/GCC/ARM_CM33_NTZ/non_secure/port.c \
  $(T)/freertos/portable/GCC/ARM_CM33_NTZ/non_secure/portasm.c \
  $(T)/freertos/portable/MemMang/heap_4.c \
  $(T)/micro-ecc/uECC.c
DEMARRAGE := $(T)/cmsis-device/Source/Templates/gcc/startup_stm32u585xx.s

NOS_OBJETS := $(patsubst %.c,$(SORTIE)/nous/%.o,$(notdir $(NOS_SOURCES)))
TIERS_OBJETS := $(patsubst %.c,$(SORTIE)/tiers/%.o,$(notdir $(TIERS_SOURCES))) $(SORTIE)/tiers/startup.o
vpath %.c . $(NOYAU) $(sort $(dir $(TIERS_SOURCES)))

.PHONY: tout nettoyer
tout: $(SORTIE)/fasoguardian.hex $(SORTIE)/fasoguardian.bin
	$(SIZE) $(SORTIE)/fasoguardian.elf

$(T)/hal/Inc:
	sh ./dependances.sh

$(SORTIE)/nous/%.o: %.c $(wildcard *.h) $(wildcard $(NOYAU)/*.h) ../fg_port.h | $(T)/hal/Inc
	@mkdir -p $(dir $@)
	$(CC) $(COMMUN) $(STRICT) -c $< -o $@

$(SORTIE)/tiers/%.o: %.c | $(T)/hal/Inc
	@mkdir -p $(dir $@)
	$(CC) $(COMMUN) $(TIERS_CFLAGS) -c $< -o $@

$(SORTIE)/tiers/startup.o: $(DEMARRAGE)
	@mkdir -p $(dir $@)
	$(CC) $(CIBLE) -x assembler-with-cpp -c $< -o $@

$(SORTIE)/fasoguardian.elf: $(NOS_OBJETS) $(TIERS_OBJETS) bracelet.ld
	$(CC) $(CIBLE) -Tbracelet.ld -Wl,--gc-sections -Wl,-Map=$(SORTIE)/fasoguardian.map -Wl,--print-memory-usage \
	  --specs=nano.specs --specs=nosys.specs -o $@ $(NOS_OBJETS) $(TIERS_OBJETS) -lc -lm

$(SORTIE)/fasoguardian.hex: $(SORTIE)/fasoguardian.elf
	$(OBJCOPY) -O ihex $< $@

$(SORTIE)/fasoguardian.bin: $(SORTIE)/fasoguardian.elf
	$(OBJCOPY) -O binary $< $@

nettoyer:
	rm -rf $(SORTIE)
