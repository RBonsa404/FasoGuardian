#!/bin/sh
# Crée, une seule fois, la clé d'envoi qui signe l'application Android, et écrit mobile/android/key.properties.
# Le magasin de clés et ses mots de passe restent hors du dépôt, dans %USERPROFILE%\.fasoguardian\android\.
# Usage : sh mobile/outils/creer-cle.sh
set -eu

ICI=$(cd "$(dirname "$0")" && pwd)
DOSSIER="${USERPROFILE:-$HOME}/.fasoguardian/android"
MAGASIN="$DOSSIER/fasoguardian-envoi.jks"
PROPRIETES="$ICI/../android/key.properties"
ALIAS=fasoguardian

if [ -f "$MAGASIN" ]; then
  echo "La clé existe déjà : $MAGASIN (rien n'est modifié)."
  exit 0
fi
command -v keytool >/dev/null || { echo "keytool introuvable : ajoutez le dossier bin d'un JDK au PATH."; exit 1; }

mkdir -p "$DOSSIER"
MOT_DE_PASSE=$(node -e "console.log(require('crypto').randomBytes(24).toString('base64url'))")

keytool -genkeypair -v -keystore "$MAGASIN" -storetype PKCS12 -alias "$ALIAS" -keyalg RSA -keysize 4096 -validity 10000 \
  -storepass "$MOT_DE_PASSE" -keypass "$MOT_DE_PASSE" \
  -dname "CN=FasoGuardian, O=Collectif Dedsec, L=Ouagadougou, C=BF" >/dev/null 2>&1

MAGASIN_GRADLE=$(cygpath -m "$MAGASIN" 2>/dev/null || echo "$MAGASIN")
cat > "$PROPRIETES" <<EOF
storeFile=$MAGASIN_GRADLE
storePassword=$MOT_DE_PASSE
keyAlias=$ALIAS
keyPassword=$MOT_DE_PASSE
EOF
cp "$PROPRIETES" "$DOSSIER/key.properties"
chmod 600 "$PROPRIETES" "$DOSSIER/key.properties" 2>/dev/null || true

echo "Clé créée : $MAGASIN"
echo "Mots de passe : $DOSSIER/key.properties (copie dans mobile/android/key.properties, ignoré par Git)."
echo "Empreinte SHA-256 du certificat :"
keytool -list -v -keystore "$MAGASIN" -alias "$ALIAS" -storepass "$MOT_DE_PASSE" | grep "SHA256:" | sed 's/^[[:space:]]*//'
echo "Sauvegardez le fichier .jks et key.properties hors de cet ordinateur."
