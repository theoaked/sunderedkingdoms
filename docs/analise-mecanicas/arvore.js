// Mapa da árvore única: desenho, navegação e montagem de personagem.
const $ = q => document.querySelector(q);
const make = (tag, attrs = {}, parent) => {
  const el = document.createElementNS("http://www.w3.org/2000/svg", tag);
  for (const k in attrs) el.setAttribute(k, attrs[k]);
  if (parent) parent.append(el);
  return el;
};
const html = (tag, props = {}, ...kids) => {
  const el = Object.assign(document.createElement(tag), props);
  el.append(...kids);
  return el;
};
const KIND = { start: "Origem", small: "Talento pequeno", notable: "Talento notável", active: "Habilidade ativa", keystone: "Pedra-chave" };
const RING = { 1: "Origens", 2: "Fronteiras", 3: "Caminhos", 4: "Domínios", 5: "Trono Partido" };
const nodes = new Map(ROOT.nodes.map(n => [n.id, n]));
const className = id => ROOT.classes.find(c => c.id === id)?.n || "";
const near = new Map(ROOT.nodes.map(n => [n.id, []]));
ROOT.edges.forEach(([a, b]) => { near.get(a).push(b); near.get(b).push(a); });
const plain = s => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();

// ---------------------------------------------------------------- estado
const KEY = "reinos-partidos-arvore";
const state = { origin: "warrior", level: 30, ranks: {}, notes: {} };
try { Object.assign(state, JSON.parse(localStorage.getItem(KEY))); } catch {}
if (!ROOT.classes.some(c => c.id === state.origin)) state.origin = "warrior";
for (const id in state.ranks) if (!nodes.has(id)) delete state.ranks[id];
const startId = () => state.origin + "_start";
state.ranks[startId()] = 1;
let selected = null, message = "";
const save = () => { try { localStorage.setItem(KEY, JSON.stringify(state)); } catch {} };
const has = id => state.ranks[id] > 0;
const maxRank = n => (n.k === "active" ? 5 : 1);
const total = () => 2 * (state.level - 1);
const spent = () => Object.entries(state.ranks).reduce((t, [id, r]) => t + nodes.get(id).c * r, 0);
const second = () => ROOT.nodes.find(n => n.n === "Segunda Origem").id;
const canStart = () => has(second()) && ROOT.nodes.filter(n => n.k === "start" && has(n.id)).length < 2;

/** Caminho mais barato do que já é seu até `goal`. */
function route(goal) {
  if (has(goal)) return [];
  if (nodes.get(goal).k === "start") return canStart() ? [goal] : null;
  const dist = new Map(), back = new Map(), open = new Set();
  for (const id in state.ranks) { dist.set(id, 0); open.add(id); }
  while (open.size) {
    let at = null;
    for (const id of open) if (at === null || dist.get(id) < dist.get(at)) at = id;
    open.delete(at);
    if (at === goal) break;
    for (const to of near.get(at)) {
      const n = nodes.get(to), d = dist.get(at) + n.c;
      if (n.k === "start" || d >= (dist.get(to) ?? Infinity)) continue;
      dist.set(to, d); back.set(to, at); open.add(to);
    }
  }
  const way = [];
  for (let at = goal; !has(at); at = back.get(at)) way.unshift(at);
  return way;
}
/** "" se dá para comprar o próximo rank do nó agora; senão o motivo. */
function blocked(id) {
  const n = nodes.get(id), gate = ROOT.gates[n.g];
  if (spent() < gate) return `O anel ${n.g} (${RING[n.g]}) abre com ${gate} pontos gastos. Faltam ${gate - spent()}.`;
  if (spent() + n.c > total()) return `Faltam pontos: custa ${n.c} e sobram ${total() - spent()}.`;
  return "";
}
function buy(id) {
  message = "";
  const way = has(id) ? [id] : route(id);
  if (!way) { message = "Só com a pedra-chave Segunda Origem."; return false; }
  for (const step of way) {
    message = blocked(step);
    if (message) return false;
    state.ranks[step] = (state.ranks[step] || 0) + 1;
  }
  return true;
}
function drop(id) {
  message = "";
  if (state.ranks[id] > 1) { state.ranks[id]--; return; }
  const rank = state.ranks[id];
  delete state.ranks[id];
  const seen = new Set(), todo = ROOT.nodes.filter(n => n.k === "start" && has(n.id)).map(n => n.id);
  while (todo.length) { const at = todo.pop(); if (seen.has(at)) continue; seen.add(at); todo.push(...near.get(at).filter(has)); }
  if (Object.keys(state.ranks).some(k => !seen.has(k))) {
    state.ranks[id] = rank;
    message = "Outros talentos dependem deste.";
  }
}
function reset() { state.ranks = { [startId()]: 1 }; message = ""; }
/** Gasta `need` pontos sem mudar o plano: primeiro ranks, depois talentos vizinhos. */
function fill(need) {
  const goal = Math.min(total(), need);
  while (spent() < goal) {
    const up = Object.keys(state.ranks).find(id => state.ranks[id] < maxRank(nodes.get(id)) && !blocked(id));
    const side = up || Object.keys(state.ranks).flatMap(id => near.get(id)).find(id => !has(id) && ["small", "notable"].includes(nodes.get(id).k) && !blocked(id));
    if (!side) return;
    state.ranks[side] = (state.ranks[side] || 0) + 1;
  }
}
function ready(r) {
  state.origin = r.c; state.level = r.l; reset();
  for (const goal of r.to) {
    for (const step of route(goal)) {
      if (spent() < ROOT.gates[nodes.get(step).g]) fill(ROOT.gates[nodes.get(step).g]);
      if (blocked(step)) break;
      state.ranks[step] = 1;
    }
  }
  for (const id of r.to) while (has(id) && state.ranks[id] < maxRank(nodes.get(id)) && !blocked(id)) state.ranks[id]++;
  message = "";
}

// ---------------------------------------------------------------- desenho
const svg = $("#tree"), view = make("g", {}, svg);
const HUES = [[1, 85], [5, 150], [9, 250], [13, 375], [17, 445]];
const hue = t => {
  const at = t < 1 ? t + 16 : t, i = HUES.findIndex(h => at <= h[0]) || 1;
  const [a, b] = [HUES[i - 1], HUES[i]];
  return a[1] + (b[1] - a[1]) * (at - a[0]) / (b[0] - a[0]);
};
// Perto do centro a cor perde a classe e vira o dourado comum.
const tint = n => `oklch(${n.g > 3 ? .8 : .74} ${[0, .13, .1, .07, .06, .08][n.g]} ${(n.g === 5 ? 85 : hue(n.t)) % 360})`;
const at = (turn, r) => { const a = (turn * 22.5 - 90) * Math.PI / 180; return [Math.cos(a) * r, Math.sin(a) * r]; };
const label = (text, turn, r, cls, fill) => {
  const [x, y] = at(turn, r), t = make("text", { x, y: y + 6, class: cls }, view);
  if (fill) t.setAttribute("style", `fill:${fill}`);
  if (cls === "cls") t.style.textAnchor = Math.abs(x) < 300 ? "middle" : x > 0 ? "start" : "end";
  t.textContent = text;
};
const defs = make("defs", {}, svg);
make("image", { id: "sheet", href: "arvore-icones.png", width: 640, height: 640 }, defs);
for (const r of [760, 568, 368, 138]) make("circle", { r, class: "ringline" }, view);
const lines = ROOT.edges.map(([a, b]) => {
  const p = nodes.get(a), q = nodes.get(b);
  return { a, b, el: make("line", { x1: p.x, y1: p.y, x2: q.x, y2: q.y, class: "edge" }, view) };
});
const SIZE = { start: 24, small: 10, notable: 17, active: 21, keystone: 22 };
const poly = (sides, r, turn = 0) => Array.from({ length: sides }, (_, i) => {
  const a = (i / sides + turn) * Math.PI * 2; return `${(Math.cos(a) * r).toFixed(1)},${(Math.sin(a) * r).toFixed(1)}`;
}).join(" ");
const drawn = new Map();
for (const n of ROOT.nodes) {
  const g = make("g", { class: `node ${n.k}`, transform: `translate(${n.x} ${n.y})`, "data-id": n.id, style: `--h:${tint(n)}` }, view);
  const r = SIZE[n.k];
  if (n.k === "active") make("polygon", { points: poly(6, r), class: "shape" }, g);
  else if (n.k === "keystone") make("polygon", { points: poly(4, r + 2), class: "shape" }, g);
  else make("circle", { r, class: "shape" }, g);
  if (n.i != null && n.k !== "small") {
    const s = n.k === "notable" ? 20 : 26;
    const box = make("svg", { x: -s / 2, y: -s / 2, width: s, height: s, viewBox: `${n.i % 20 * 32} ${Math.floor(n.i / 20) * 32} 32 32`, class: "ico" }, g);
    make("use", { href: "#sheet" }, box);
  }
  if (n.k === "active") make("text", { x: 0, y: -r - 3, class: "rank" }, g);
  if (n.k !== "small" && n.k !== "start") make("text", { x: 0, y: r + 13, class: "cap" }, g).textContent = n.n;
  drawn.set(n.id, g);
}
ROOT.classes.forEach((c, i) => label(c.n, i, 1056, "cls", tint({ g: 1, t: i })));
ROOT.frontiers.forEach((f, i) => label(f.n, i + .5, 958, "zone f"));
ROOT.paths.forEach((p, k) => label(p, 2 * k, 578, "zone"));
ROOT.domains.forEach((d, k) => label(d, 4 * k + 1, 362, "zone"));
label("Trono Partido", 0, 146, "zone");

// ---------------------------------------------------------------- câmera
const cam = { x: 0, y: 0, z: .4 };
const box = () => svg.getBoundingClientRect();
const apply = () => {
  const b = box();
  view.setAttribute("transform", `translate(${b.width / 2 - cam.x * cam.z} ${b.height / 2 - cam.y * cam.z}) scale(${cam.z})`);
  svg.classList.toggle("far", cam.z < .52);
  svg.classList.toggle("mid", cam.z >= .52 && cam.z < .95);
};
const whole = () => { const b = box(); Object.assign(cam, { x: 0, y: 0, z: Math.min(b.width / 2480, b.height / 2200) }); apply(); };
const zoom = (k, px, py) => {
  const b = box(), dx = (px ?? b.width / 2) - b.width / 2, dy = (py ?? b.height / 2) - b.height / 2;
  const z = Math.min(3, Math.max(.2, cam.z * k));
  cam.x += dx / cam.z - dx / z; cam.y += dy / cam.z - dy / z; cam.z = z; apply();
};
const focusNode = (id, z = 1.25) => { const n = nodes.get(id); Object.assign(cam, { x: n.x, y: n.y, z: Math.max(cam.z, z) }); apply(); };
svg.addEventListener("wheel", e => { e.preventDefault(); const b = box(); zoom(Math.exp(-e.deltaY * .0014), e.clientX - b.left, e.clientY - b.top); }, { passive: false });
const fingers = new Map();
let moved = 0;
svg.addEventListener("pointerdown", e => { fingers.set(e.pointerId, [e.clientX, e.clientY]); if (fingers.size === 1) moved = 0; });
addEventListener("pointermove", e => {
  const old = fingers.get(e.pointerId);
  if (!old) return;
  const now = [e.clientX, e.clientY], other = [...fingers].find(([id]) => id !== e.pointerId)?.[1];
  moved += Math.hypot(now[0] - old[0], now[1] - old[1]);
  if (other) {
    const b = box(), gap = p => Math.hypot(p[0] - other[0], p[1] - other[1]);
    zoom(gap(now) / Math.max(1, gap(old)), (now[0] + other[0]) / 2 - b.left, (now[1] + other[1]) / 2 - b.top);
  } else if (moved > 4) { cam.x -= (now[0] - old[0]) / cam.z; cam.y -= (now[1] - old[1]) / cam.z; svg.classList.add("drag"); apply(); }
  fingers.set(e.pointerId, now);
});
for (const ev of ["pointerup", "pointercancel"]) addEventListener(ev, e => { fingers.delete(e.pointerId); svg.classList.remove("drag"); });
svg.addEventListener("click", e => { if (moved > 4) return; const g = e.target.closest(".node"); select(g ? g.dataset.id : null); });
svg.addEventListener("dblclick", e => { const g = e.target.closest(".node"); if (g) { buy(g.dataset.id); draw(); } });
svg.addEventListener("keydown", e => {
  const step = { ArrowLeft: [-80, 0], ArrowRight: [80, 0], ArrowUp: [0, -80], ArrowDown: [0, 80] }[e.key];
  if (step) { cam.x += step[0] / cam.z; cam.y += step[1] / cam.z; apply(); } else if (e.key === "+" || e.key === "=") zoom(1.25); else if (e.key === "-") zoom(.8); else if (e.key === "0") whole(); else return;
  e.preventDefault();
});
const tipBox = $("#tip");
svg.addEventListener("pointermove", e => {
  const g = !fingers.size && e.target.closest(".node");
  if (!g) { tipBox.hidden = true; return; }
  const n = nodes.get(g.dataset.id);
  tipBox.textContent = `${n.n}: ${n.d || n.gain}`;
  tipBox.hidden = false;
  const r = tipBox.getBoundingClientRect();
  tipBox.style.left = Math.max(8, Math.min(e.clientX + 14, innerWidth - r.width - 8)) + "px";
  tipBox.style.top = (e.clientY + r.height + 24 > innerHeight ? e.clientY - r.height - 12 : e.clientY + 16) + "px";
});
svg.addEventListener("pointerleave", () => (tipBox.hidden = true));

// ---------------------------------------------------------------- painel
const side = $("#side");
const jump = (id, text) => html("button", { type: "button", className: "link", textContent: text ?? nodes.get(id).n, onclick: () => go(id) });
function go(id) { select(id); focusNode(id); svg.scrollIntoView({ block: "center" }); }
function select(id) { selected = id; message = ""; draw(); side.scrollTop = 0; }
const act = (text, fn, main) => html("button", { type: "button", className: main ? "btn main" : "btn", textContent: text, onclick: () => { fn(); draw(); } });
const amount = (key, v) => {
  const [name, pct, neg] = ROOT.labels[key], n = Math.abs(pct ? v * 100 : v).toFixed(1).replace(/\.0$/, "").replace(".", ",");
  return key === "portal_return" ? name : `${neg || v < 0 ? "-" : "+"}${n}${pct ? "%" : ""} ${name}`;
};
function panel() {
  side.replaceChildren();
  const n = nodes.get(selected);
  if (!n) return summary();
  side.append(html("h2", { textContent: n.n }), html("p", { className: "note", textContent: `${KIND[n.k]}${n.cat ? ", " + n.cat.toLowerCase() : ""} · anel ${n.g}, ${n.a}` }));
  if (n.gain) side.append(html("p", {}, html("span", { className: "gain", textContent: "Ganha: " }), n.gain), html("p", {}, html("span", { className: "price", textContent: "Custa: " }), n.price));
  if (n.d) side.append(html("p", { textContent: n.d }));
  if (n.f) side.append(html("p", { className: "note", textContent: `${n.f}. Cada rank acima do 1º: +10% de poder, -3% de recarga.` }));
  if (n.w) side.append(html("p", { textContent: "Exige arco." }));
  if (n.ch) side.append(html("p", {}, html("b", { textContent: "Muda: " }), n.ch));
  if (n.from) side.append(html("p", {}, html("b", { textContent: "Vem da técnica: " }), `${n.from}. Todo personagem já tem esquiva, então ela passa a melhorar a de todos.`));
  if (n.m?.length) side.append(html("h3", { textContent: "Absorve" }), html("ul", {}, ...n.m.map(([a, b]) => html("li", {}, html("b", { textContent: a }), `: ${b}.`))));
  if (n.o?.length) side.append(html("p", { className: "note", textContent: `Hoje em: ${[...new Set(n.o)].map(className).join(", ")}` }));
  if (n.new) side.append(html("p", { className: "note", textContent: "Novo: não existe na árvore atual." }));
  const box = html("div", { className: "acts" }), way = has(n.id) ? [] : route(n.id);
  if (!has(n.id)) {
    const cost = way?.reduce((t, id) => t + nodes.get(id).c, 0);
    if (way) box.append(act(way.length > 1 ? `Comprar caminho (${cost} pontos)` : `Comprar (${cost} ${cost === 1 ? "ponto" : "pontos"})`, () => buy(n.id), true));
    else side.append(html("p", { textContent: "Origem de outra classe. Dá para chegar aos talentos dela pelas fronteiras." }));
  } else {
    if (state.ranks[n.id] < maxRank(n)) box.append(act(`Subir para o rank ${state.ranks[n.id] + 1} (${n.c} pontos)`, () => buy(n.id), true));
    if (n.id !== startId()) box.append(act(state.ranks[n.id] > 1 ? "Baixar um rank" : "Devolver", () => drop(n.id)));
  }
  side.append(box);
  if (message) side.append(html("p", { className: "why", textContent: message, role: "status" }));
  const note = html("textarea", { value: state.notes[n.id] || "", placeholder: "Ex.: trocar de lugar, ficou fraco, não unir", ariaLabel: `Anotação sobre ${n.n}` });
  note.oninput = () => { if (note.value.trim()) state.notes[n.id] = note.value; else delete state.notes[n.id]; save(); marks(); };
  side.append(html("h3", { textContent: "Sua anotação" }), note);
  side.append(html("div", { className: "acts" }, act("Ver o personagem", () => (selected = null))));
}
function summary() {
  const mine = Object.keys(state.ranks).map(id => nodes.get(id)), sum = {};
  mine.forEach(n => Object.entries(n.e || {}).forEach(([k, v]) => (sum[k] = (sum[k] || 0) + v)));
  side.append(html("h2", { textContent: `${className(state.origin)}, nível ${state.level}` }));
  if (mine.length === 1) side.append(html("p", { textContent: "Clique em qualquer nó para ler. O botão Comprar caminho gasta só o necessário para chegar lá; dois cliques fazem o mesmo." }), html("p", { textContent: "Ou escolha uma rota pronta acima." }));
  const list = (title, kind) => { const l = mine.filter(n => kind.includes(n.k)); if (l.length) side.append(html("h3", { textContent: title }), html("ul", {}, ...l.map(n => html("li", {}, jump(n.id), n.k === "active" ? ` ${state.ranks[n.id]}/5` : "")))); };
  list("Habilidades", ["active"]); list("Pedras-chave", ["keystone"]); list("Notáveis", ["notable"]);
  if (Object.keys(sum).length) side.append(html("h3", { textContent: "Soma dos talentos" }), html("ul", {}, ...Object.entries(sum).map(([k, v]) => html("li", { textContent: amount(k, v) }))));
  if (message) side.append(html("p", { className: "why", textContent: message, role: "status" }));
}
function marks() {
  const n = Object.keys(state.notes).length;
  drawn.forEach((g, id) => g.classList.toggle("noted", !!state.notes[id]));
  $("#copy").disabled = !n;
  $("#copy").textContent = n ? `Copiar anotações (${n})` : "Copiar anotações";
}
function draw() {
  const way = selected && !has(selected) ? route(selected) || [] : [], on = new Set(way);
  drawn.forEach((g, id) => {
    g.classList.toggle("on", has(id)); g.classList.toggle("sel", id === selected);
    const rank = g.querySelector(".rank"); if (rank) rank.textContent = has(id) ? `${state.ranks[id]}/5` : "";
  });
  for (const l of lines) {
    const mine = has(l.a) && has(l.b);
    l.el.setAttribute("class", `edge${mine ? " on" : on.size && (on.has(l.a) || has(l.a)) && (on.has(l.b) || has(l.b)) ? " way" : ""}`);
  }
  $("#origin").value = state.origin; $("#level").value = state.level; $("#lv").textContent = state.level;
  $("#left").textContent = total() - spent(); $("#of").textContent = total();
  panel(); marks(); save();
}

// ---------------------------------------------------------------- controles
ROOT.classes.forEach(c => $("#origin").append(new Option(c.n, c.id)));
ROOT.routes.forEach((r, i) => $("#ready").append(new Option(`${r.n} (nível ${r.l})`, i)));
[...new Set(ROOT.nodes.map(n => n.cat).filter(Boolean))].sort().forEach(c => $("#kind").append(new Option(c, "cat:" + c)));
$("#origin").onchange = e => { state.origin = e.target.value; reset(); $("#ready").value = ""; selected = null; draw(); focusNode(startId(), .8); };
$("#level").oninput = e => { state.level = +e.target.value; if (spent() > total()) { reset(); message = "O nível não paga mais essa montagem, então ela foi limpa."; } draw(); };
$("#ready").onchange = e => { if (e.target.value === "") return; ready(ROOT.routes[e.target.value]); selected = null; draw(); whole(); };
$("#clear").onclick = () => { reset(); $("#ready").value = ""; selected = null; draw(); };
const tests = { active: n => n.k === "active", notable: n => n.k === "notable", keystone: n => n.k === "keystone", merged: n => n.m?.length || n.from, new: n => n.new };
function filter() {
  const words = plain($("#find").value).split(/\s+/).filter(Boolean), kind = $("#kind").value;
  const hit = n => (!kind || (kind.startsWith("cat:") ? n.cat === kind.slice(4) : tests[kind](n)))
    && words.every(w => plain([n.n, n.d, n.gain, n.price, n.a, ...(n.o || []).map(className), ...(n.m || []).flat()].join(" ")).includes(w));
  const found = words.length || kind ? ROOT.nodes.filter(hit) : [];
  svg.classList.toggle("filtering", !!(words.length || kind));
  drawn.forEach(g => g.classList.remove("hit"));
  found.forEach(n => drawn.get(n.id).classList.add("hit"));
  $("#hits").textContent = words.length || kind ? `${found.length} ${found.length === 1 ? "nó" : "nós"}` : "";
  return found;
}
$("#find").oninput = $("#kind").onchange = filter;
$("#find").onkeydown = e => { if (e.key === "Enter") { const l = filter(); const i = l.findIndex(n => n.id === selected); if (l.length) { select(l[(i + 1) % l.length].id); focusNode(selected); } } };
$("#in").onclick = () => zoom(1.3); $("#out").onclick = () => zoom(1 / 1.3); $("#all").onclick = whole;
$("#copy").onclick = async () => {
  const text = Object.entries(state.notes).map(([id, t]) => `- ${nodes.get(id)?.n} (${nodes.get(id)?.a}): ${t.trim()}`).join("\n");
  try { await navigator.clipboard.writeText(text); $("#copy").textContent = "Copiado"; } catch { prompt("Copie o texto:", text); }
};

// ---------------------------------------------------------------- tabelas
const row = (...cells) => html("tr", {}, ...cells.map(c => html("td", {}, c)));
ROOT.merged.forEach(m => $("#merged").append(row(html("span", {}, html("b", { textContent: m.old }), ` (${className(m.from)})`), jump(m.to), m.why, m.gain)));
ROOT.nodes.filter(n => n.from).forEach(n => $("#merged").append(row(html("span", {}, html("b", { textContent: n.from }), ` (${className(n.o[0])})`), jump(n.id, `${n.n}, agora talento`), "Todo personagem já tem esquiva", n.d)));
ROOT.nodes.filter(n => n.k === "keystone").forEach(n => $("#keys").append(row(jump(n.id), n.a, n.gain, n.price)));
ROOT.frontiers.forEach((f, i) => $("#borders").append(row(html("b", { textContent: f.n }), `${ROOT.classes[i].n} e ${ROOT.classes[(i + 1) % 16].n}`, f.why,
  html("span", {}, ...ROOT.nodes.filter(n => n.a === f.n && n.k === "active").flatMap((n, j) => [j ? ", " : "", jump(n.id)])))));
ROOT.spells.forEach(s => {
  const n = nodes.get(s.to), tr = row(html("b", { textContent: s.n }), className(s.c), jump(s.to, n.n === s.n ? "Ver no mapa" : `Unida a ${n.n}`), `Anel ${n.g}, ${n.a}`);
  tr.dataset.text = plain(`${s.n} ${className(s.c)} ${n.n} ${n.a}`);
  $("#spells").append(tr);
});
$("#cut").oninput = e => { const w = plain(e.target.value); document.querySelectorAll("#spells tr[data-text]").forEach(tr => (tr.hidden = !tr.dataset.text.includes(w))); };
ROOT.effects.forEach(e => $("#effects").append(row(e.n[0].toUpperCase() + e.n.slice(1), String(e.now), String(e.trees), e.new ? String(e.new) : "Na pedra-chave Ressurreição")));

new ResizeObserver(apply).observe(svg);
whole(); draw();
