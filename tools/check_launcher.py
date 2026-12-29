"""Confere launcher/ com um servidor local que imita o GitHub.

python tools/check_launcher.py   (o .bat só roda no Windows; o .sh precisa de sh e curl)
"""
import hashlib, http.server, json, os, re, shutil, subprocess, sys, tempfile, threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.stdout.reconfigure(encoding="utf-8")
state = {"assets": {}, "up": True, "cut": False, "corrupt": False, "log": []}
fails = 0


class GitHub(http.server.BaseHTTPRequestHandler):
	def log_message(self, *_): pass

	def do_GET(self):
		state["log"].append((self.path, self.headers.get("Range")))
		if not state["up"]:
			return self.send_error(503)
		if self.path == "/old":  # repositório renomeado
			self.send_response(301); self.send_header("Location", "/latest"); self.send_header("Content-Length", "0")
			return self.end_headers()
		if self.path == "/latest":
			host = "http://127.0.0.1:%d/" % self.server.server_port
			body = json.dumps({"tag_name": "vX", "name": "Teste, {vírgula}", "assets": [
				{"name": n, "uploader": {"login": "x"}, "size": len(d), "digest": "sha256:" + hashlib.sha256(d).hexdigest(),
					"browser_download_url": host + n} for n, d in state["assets"].items()],
				"body": 'texto "name":"falso.x86_64", "digest":"sha256:00"'}, indent=state.get("indent")).encode()
			self.send_response(200); self.send_header("Content-Type", "application/json")
			self.send_header("Content-Length", str(len(body))); self.end_headers()
			return self.wfile.write(body)
		data = state["assets"][self.path[1:]]
		if state["corrupt"]:
			data = b"x" * len(data)
		start = int((self.headers.get("Range") or "bytes=0-")[6:].split("-")[0])
		self.send_response(206 if start else 200)
		if start:
			self.send_header("Content-Range", "bytes %d-%d/%d" % (start, len(data) - 1, len(data)))
		self.send_header("Content-Length", str(len(data) - start)); self.end_headers()
		self.wfile.write(data[start:start + (len(data) - start) // 2] if state["cut"] else data[start:])


def expect(ok, what):
	global fails
	if not ok:
		fails += 1
	print(("ok      " if ok else "FALHOU  ") + what)


def downloads():
	return [p for p in state["log"] if p[0] not in ("/latest", "/old")]


def stub(kind, tmp, version):
	"""Um 'jogo' que só anota a versão e os argumentos."""
	if kind == "sh":
		return ('#!/bin/sh\necho "%s $*" > ran.txt\n#%s\n' % (version, "z" * 5000)).encode()
	src = ('using System.IO;class P{static void Main(string[] a){File.WriteAllText("ran.txt","%s "+string.Join(" ",a));}}' % version)
	out = tmp / (version + ".exe")
	subprocess.run(["powershell", "-NoProfile", "-Command", "Add-Type -TypeDefinition '%s' -OutputAssembly '%s' -OutputType ConsoleApplication"
		% (src, out)], check=True)
	return out.read_bytes()


def scenario(kind, port):
	print("===", kind)
	ext = {"sh": ".x86_64", "bat": ".exe"}[kind]
	tmp = Path(tempfile.mkdtemp(prefix="launcher ç "))  # espaço e acento no caminho
	v1, v2, v3 = (stub(kind, tmp, v) for v in ("v1", "v2", "v3"))
	source = (ROOT / "launcher" / ("Sundered_Kingdoms." + kind)).read_bytes()
	text, n = re.subn(rb"https://api\.github\.com/[\w/]+", b"http://127.0.0.1:%d/old" % port, source)
	expect(n == 1, "um só endereço no script")
	script = tmp / ("Sundered_Kingdoms." + kind)
	script.write_bytes(text)
	game = tmp / "sundered_kingdoms"
	ran = game / "ran.txt"
	env = dict(os.environ)

	def play(*args):
		state["log"].clear()
		ran.unlink(missing_ok=True)
		command = ["sh", script.as_posix()] if kind == "sh" else ["cmd", "/c", str(script)]
		done = subprocess.run(command + list(args), cwd=ROOT.anchor, env=env, stdin=subprocess.DEVNULL, capture_output=True, timeout=60)
		for _ in range(50):  # o .bat não espera o jogo
			if ran.exists() and ran.read_text().strip() or done.returncode:
				break
			threading.Event().wait(0.1)
		out = (done.stdout + done.stderr).decode("utf-8", "replace")
		return done.returncode, ran.read_text().strip() if ran.exists() else "", out

	def files():
		return sorted(p.name for p in game.iterdir() if p.name != "ran.txt")

	def publish(**assets):
		state["assets"] = {k + ext: v for k, v in assets.items()}
		state["assets"]["notas.txt"] = b"n"
		if kind == "bat":
			state["assets"] = {"Jogo.console.exe": b"c", **state["assets"]}

	state.update(up=False, cut=False, corrupt=False, indent=None)
	code, what, _ = play()
	expect(code == 1 and not what, "sem internet e sem jogo: avisa e sai com erro")
	state["up"] = True
	publish(Jogo_v1=v1)
	code, what, out = play("--lang=en", "dois")
	expect(code == 0 and what == "v1 --lang=en dois", "primeira vez: baixa e abre com os argumentos (%s) %s" % (what, "" if what else out))
	code, what, _ = play()
	expect(what == "v1" and not downloads(), "já atualizado: abre sem baixar")
	state["indent"] = 2
	code, what, _ = play()
	expect(what == "v1" and not downloads(), "resposta formatada também serve")
	(tmp / "meu.txt").write_text("x"); (game / "outro.txt").write_text("x")
	publish(Jogo_v2=v2)
	code, what, _ = play()
	expect(what == "v2" and files() == ["Jogo_v2" + ext, "outro.txt", "version.txt"], "versão nova: troca e apaga só a antiga %s" % files())
	publish(Jogo_v2=v3)
	expect(play()[1] == "v3", "release refeita com o mesmo nome: atualiza")
	publish(Jogo_v1=v1)
	state["corrupt"] = True
	code, what, _ = play()
	expect(what == "v3" and files() == ["Jogo_v2" + ext, "outro.txt", "version.txt"], "arquivo com defeito: descarta e abre a instalada")
	state.update(corrupt=False, cut=True)
	code, what, _ = play()
	part = [f for f in files() if f.endswith(".part")]
	expect(what == "v3" and len(part) == 1, "queda no meio: abre a instalada e guarda o pedaço")
	state["cut"] = False
	code, what, _ = play()
	expect(what == "v1" and downloads()[0][1] and len(files()) == 3, "na vez seguinte continua de onde parou (%s)" % downloads())
	state["up"] = False
	code, what, _ = play()
	expect(code == 0 and what == "v1", "sem internet: abre a instalada")
	state["up"] = True
	state["assets"] = {"outro_sistema.zip": b"z"}
	expect(play()[1] == "v1", "release sem arquivo deste sistema: abre a instalada")
	if kind == "sh":
		# Aberto pela Steam: sem terminal, com janela de progresso.
		(tmp / "bin").mkdir()
		zenity = tmp / "bin" / "zenity"
		zenity.write_bytes(b'#!/bin/sh\necho "$1 [$LD_PRELOAD]" >> "$ZLOG"\ncase $1 in --progress) cat >> "$ZLOG" ;; esac\n')
		zenity.chmod(0o755)
		env.update(PATH=str(tmp / "bin") + os.pathsep + env["PATH"], DISPLAY=":0", ZLOG=(tmp / "z.log").as_posix())
		publish(Jogo_v2=v2)
		expect(play()[1] == "v2", "pela Steam: atualiza")
		log = (tmp / "z.log").read_text().split()
		expect(log[0] == "--progress" and log[-1] == "100", "janela mostra o progresso até 100 (%s)" % log)
	shutil.rmtree(tmp, ignore_errors=True)


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), GitHub)
threading.Thread(target=server.serve_forever, daemon=True).start()
for kind in ["sh"] + (["bat"] if os.name == "nt" else []):
	scenario(kind, server.server_port)
print("check_launcher: %d falha(s)" % fails)
sys.exit(1 if fails else 0)
