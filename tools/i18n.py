"""Tradução do jogo. O português dos dados e do código é a fonte; cada arquivo
de data/i18n/en/ é um dicionário {"texto em português": "texto em inglês"}.

  python tools/i18n.py check           falta, sobra e marcadores que não batem
  python tools/i18n.py missing [saida] escreve o que falta, para traduzir
  python tools/i18n.py prune           tira das tabelas o que não existe mais
"""
import collections, glob, io, json, os, re, sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
OUT = "data/i18n/en"
SKIP_KEYS = {"when", "if", "rows", "script", "node"}
SKIP_FILES = ("data/i18n/", "data/vfx")
WORD = re.compile(r"[À-ÿ]|\S \S|(?<![A-Za-z/_%])[A-Z][a-z]")
# Palavra solta em minúsculas: is_text não a vê no código, mas pode estar em uso.
LOOSE = re.compile(r"[a-zà-ÿ]+")
MARKS = re.compile(r"\{[a-z_]+\}|%(?:\d*\.?\d*[dsf]|%)|\[/?[a-z_]+(?:=[^\]]*)?\]|\n")


def is_text(s):
    return bool(WORD.search(s)) and "res://" not in s and not re.fullmatch(r"[a-z0-9_:!.]+|[A-Za-z]+Spawn\d*", s)


def data_strings():
    """(texto, arquivo, caminho) na ordem de leitura."""
    def walk(o, path, f):
        if isinstance(o, dict):
            for k, v in o.items():
                if not (k.startswith("_") or k.endswith("_doc") or k in SKIP_KEYS):
                    yield from walk(v, path + [str(k)], f)
        elif isinstance(o, list):
            for i, v in enumerate(o):
                yield from walk(v, path + [str(i)], f)
        elif isinstance(o, str) and is_text(o):
            yield o, f, path
    for f in sorted(glob.glob("data/**/*.json", recursive=True)):
        f = f.replace("\\", "/")
        if not f.startswith(SKIP_FILES):
            yield from walk(json.load(io.open(f, encoding="utf-8")), [], f)


STRING = re.compile(r'&?"((?:[^"\\]|\\.)*)"')
SILENT = re.compile(r"\b(push_error|push_warning|print|printerr|assert|print_debug)\(")
# Texto logo depois disto é caminho ou nome de nó, não texto de tela.
NODE = re.compile(r"(\b(preload|load|get_node|get_node_or_null|has_node|find_child|node_name|is_class|has_signal|has_meta|get_meta|set_meta|_set_text)\(|\bname = )$")


def unescape(s):
    return s.replace("\\n", "\n").replace("\\t", "\t").replace('\\"', '"').replace("\\\\", "\\")


def split_literals():
    """Aspas que não fecham na linha: o texto escaparia da busca acima."""
    for f in sorted(glob.glob("scenes/**/*.gd", recursive=True) + glob.glob("scripts/**/*.gd", recursive=True)):
        for n, line in enumerate(io.open(f, encoding="utf-8"), 1):
            rest = STRING.sub("", line).split("#")[0]
            if '"' in rest and '"""' not in line and "shader_type" not in line and rest.strip() != '}"':
                yield "%s:%d" % (f.replace("\\", "/"), n)


def code_strings():
    for f in sorted(glob.glob("scenes/**/*.gd", recursive=True) + glob.glob("scripts/**/*.gd", recursive=True)):
        f = f.replace("\\", "/")
        for n, line in enumerate(io.open(f, encoding="utf-8"), 1):
            body = line.strip()
            if body.startswith("#") or SILENT.search(body):
                continue
            for m in STRING.finditer(body):
                s = unescape(m.group(1))
                if NODE.search(body[:m.start()]):
                    continue
                if is_text(s) or "Lang.t(" in body[max(0, m.start() - 8):m.start()]:
                    yield s, f, [str(n)]
    for f in sorted(glob.glob("scenes/**/*.tscn", recursive=True)):
        for m in re.finditer(r'^(npc_name|text|display_name|label|prompt|tooltip_text|title|place_name|name_text|placeholder_text) = "((?:[^"\\]|\\.)*)"', io.open(f, encoding="utf-8").read(), re.M):
            if is_text(m.group(2)):
                yield unescape(m.group(2)), f.replace("\\", "/"), [m.group(1)]


def tables():
    out = {}
    for f in sorted(glob.glob(OUT + "/*.json")):
        out[f.replace("\\", "/")] = json.load(io.open(f, encoding="utf-8"))
    return out


def save(path, table):
    io.open(path, "w", encoding="utf-8", newline="\n").write(json.dumps(table, ensure_ascii=False, indent="\t") + "\n")


def ignored():
    path = "tools/i18n_ignore.txt"
    return set(unescape(l.rstrip("\n")) for l in io.open(path, encoding="utf-8")) if os.path.exists(path) else set()


def main(cmd, arg=None):
    known, dup = {}, []
    for f, t in tables().items():
        for k, v in t.items():
            if k in known and known[k] != v:
                dup.append(k)
            known[k] = v
    skip = ignored()
    used = collections.OrderedDict()
    for s, f, p in list(data_strings()) + list(code_strings()):
        if s not in skip:
            used.setdefault(s, (f, p))
    missing = [s for s in used if s not in known]
    if cmd == "missing":
        out = io.open(arg, "w", encoding="utf-8") if arg else sys.stdout
        for s in missing:
            out.write("%s\t%s\t%s\n" % (used[s][0], "/".join(used[s][1]), json.dumps(s, ensure_ascii=False)))
        return 0
    if cmd == "prune":
        for f, t in tables().items():
            save(f, {k: v for k, v in t.items() if k in used or LOOSE.fullmatch(k)})
        return 0
    bad = [(k, v) for k, v in known.items() if sorted(MARKS.findall(k)) != sorted(MARKS.findall(v))]
    for s in missing[:40]:
        print("FALTA  %s  %r" % (used[s][0], s[:110]))
    split = list(split_literals())
    for at in split:
        print("QUEBRA DE LINHA dentro do texto (use \\n)  " + at)
    for k, v in bad[:40]:
        print("MARCADOR  %r -> %r" % (k[:90], v[:90]))
    for k in dup[:20]:
        print("DUPLICADO  %r" % k[:100])
    stale = [k for k in known if k not in used and not LOOSE.fullmatch(k)]
    for k in stale[:10]:
        print("SOBRA  %r" % k[:100])
    print("%d textos, %d faltam, %d com marcador diferente, %d duplicados, %d sobram" % (len(used), len(missing), len(bad), len(dup), len(stale)))
    return 1 if missing or bad or dup or split else 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(*(sys.argv[1:] or ["check"])))
