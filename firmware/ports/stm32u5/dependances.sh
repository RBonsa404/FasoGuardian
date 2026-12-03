#!/usr/bin/env sh
# Récupère les bibliothèques tierces du port STM32U585, aux versions figées, dans ports/stm32u5/tiers (ignoré par
# Git). Chaque dépôt n'est cloné qu'une fois ; supprimer tiers/ pour repartir de zéro.
set -eu
ICI="$(cd "$(dirname "$0")" && pwd)"
TIERS="$ICI/tiers"
mkdir -p "$TIERS"

cloner() { # dossier, dépôt, étiquette
  [ -d "$TIERS/$1/.git" ] && return 0
  git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$3" "https://github.com/$2.git" "$TIERS/$1"
}

cloner hal STMicroelectronics/stm32u5xx-hal-driver v1.6.3
cloner cmsis-device STMicroelectronics/cmsis-device-u5 v1.4.3
cloner freertos FreeRTOS/FreeRTOS-Kernel V11.3.3
cloner micro-ecc kmackay/micro-ecc v1.1
if [ ! -d "$TIERS/cmsis-core/Include" ]; then
  # Seuls les en-têtes du cœur Cortex-M servent : clone partiel de CMSIS 5.9.0.
  git -c advice.detachedHead=false clone --quiet --depth 1 --branch 5.9.0 --filter=blob:none --sparse \
      https://github.com/ARM-software/CMSIS_5.git "$TIERS/cmsis5"
  git -C "$TIERS/cmsis5" sparse-checkout set CMSIS/Core/Include
  mkdir -p "$TIERS/cmsis-core"
  cp -r "$TIERS/cmsis5/CMSIS/Core/Include" "$TIERS/cmsis-core/Include"
  rm -rf "$TIERS/cmsis5"
fi
echo "dépendances prêtes dans $TIERS"
