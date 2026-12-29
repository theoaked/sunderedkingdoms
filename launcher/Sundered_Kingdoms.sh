#!/bin/sh
# Baixa a versão mais nova do jogo no GitHub, se houver, e abre.
# Sem internet, abre a que já está instalada. Tudo fica em sundered_kingdoms/,
# ao lado deste arquivo; os saves ficam em outra pasta e nunca são tocados.
set -u

api="https://api.github.com/repos/theoaked/sunderedkingdoms/releases/latest"

# A Steam pode iniciar o script fora da pasta do jogo.
cd -P -- "$(dirname -- "$0")" || exit 1
mkdir -p sundered_kingdoms && cd sundered_kingdoms || exit 1

# As bibliotecas que a Steam injeta quebram os programas do sistema.
sys() { env -u LD_LIBRARY_PATH -u LD_PRELOAD "$@"; }

# Sem terminal (Steam, atalho), os avisos aparecem numa janela, se houver zenity.
window() { [ ! -t 2 ] && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v zenity >/dev/null 2>&1; }

size_of() { if [ -f "$1" ]; then wc -c <"$1" | tr -d ' '; else echo 0; fi; }

matches() { [ "$(sha256sum "$1" 2>/dev/null | cut -d' ' -f1)" = "$2" ]; }

# Imprime "nome sha256 tamanho url" do executável de Linux da última release.
latest() {
	sys curl -fsSL --connect-timeout 5 --max-time 15 -A sundered-kingdoms-launcher "$api" |
		tr ',{}' '\n\n\n' | sed 's/^[[:space:]]*//; s/": */":/' | awk -F'":"?' '
			{ gsub(/["[:space:]]+$/, "") }
			/^"name":/ { name = $2 }
			/^"size":/ { size = $2 }
			/^"digest":"sha256:/ { sha = $2; sub(/^sha256:/, "", sha) }
			/^"browser_download_url":/ {
				if (name ~ /^[A-Za-z0-9._-]+\.x86_64$/ && sha != "") { print name, sha, size, $2; exit }
				sha = ""
			}'
}

# Continua de onde parou, se a última vez foi interrompida.
download() {
	set -- -fL --connect-timeout 10 --retry 3 -C - -o "$1" "$2"
	if window; then
		sys curl -# "$@" 2>&1 |
			awk -v RS='\r' '{ gsub(/[^0-9.]/, ""); if ($0 != "") { print int($0); fflush() } }' |
			sys zenity --progress --auto-close --width=360 --title="Sundered Kingdoms" --text="Baixando a nova versão..."
	else
		sys curl -# "$@"
	fi
}

update() {
	release=$(latest)
	if [ -z "$release" ]; then
		echo "Não consegui consultar a última versão." >&2
		return
	fi
	read -r name sha size url <<-END
		$release
	END
	if [ "$sha" = "$have_sha" ]; then return; fi
	echo "Nova versão: $name" >&2
	part="$sha.part"
	for old in *.part; do
		if [ "$old" != "$part" ]; then rm -f -- "$old"; fi
	done
	if [ "$(size_of "$part")" != "$size" ]; then download "$part" "$url"; fi
	if ! matches "$part" "$sha"; then
		# Incompleto fica para continuar depois; inteiro e diferente é lixo.
		if [ "$(size_of "$part")" -ge "$size" ]; then rm -f -- "$part"; fi
		echo "O download não terminou direito." >&2
		return
	fi
	chmod u+x "$part" && mv -f -- "$part" "$name" && printf '%s %s\n' "$name" "$sha" >version.txt || return
	for old in *.x86_64; do
		if [ "$old" != "$name" ]; then rm -f -- "$old"; fi
	done
	have=$name
}

have="" have_sha=""
if [ -f version.txt ]; then read -r have have_sha <version.txt; fi
if [ ! -f "./$have" ]; then have="" have_sha=""; fi

update

if [ -z "$have" ]; then
	message="Não foi possível baixar o jogo. Verifique a internet e tente de novo."
	echo "$message" >&2
	if window; then sys zenity --error --title="Sundered Kingdoms" --text="$message"; fi
	exit 1
fi
exec "./$have" "$@"
