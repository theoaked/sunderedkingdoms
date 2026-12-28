#!/bin/sh
set -eu

# A Steam pode iniciar o script fora da pasta do jogo.
cd -P -- "$(dirname -- "$0")"
game="./Linux_Sundered_Kingdoms_v8.x86_64"

if [ ! -f "$game" ]; then
    echo "Coloque Linux_Sundered_Kingdoms_v8.x86_64 na mesma pasta deste script." >&2
    exit 1
fi

if [ ! -x "$game" ]; then
    chmod u+x "$game"
fi

exec "$game" "$@"
