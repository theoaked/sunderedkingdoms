"""Baixa as gravações usadas por build_sounds.py e build_ambience.py.

    python tools/fetch_sounds.py <pasta>

Traz sozinho o que está no Internet Archive e no National Park Service. Os
pacotes do OpenGameArt têm de ser baixados pelo navegador, porque o site não
aceita programas: extraia cada um na subpasta indicada.
"""
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

LIST = json.loads((Path(__file__).parent / "sound_sources.json").read_text(encoding="utf-8"))


def fetch(job):
    path, url = job
    if path.exists():
        return
    request = urllib.request.Request(url, headers={"User-Agent": "game-audio-reference-fetcher/1.0"})
    with urllib.request.urlopen(request, timeout=90) as r:
        data = r.read()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    root = Path(sys.argv[1])
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(fetch, [(root / (name + ".mp3"), url) for name, url in LIST["direct"].items()]))
    missing = {k: v for k, v in LIST["packs"].items() if not (root / k).is_dir()}
    print(f"{len(LIST['direct'])} gravações em {root}")
    for name, page in missing.items():
        print(f"Baixe pelo navegador e extraia em {root / name}: {page}")


if __name__ == "__main__":
    main()
