// Comportamento comum: dica dos gráficos, índice lateral, filtro e tarefas marcadas.
const tip = document.body.appendChild(Object.assign(document.createElement("div"), { id: "tip", hidden: true }));
const show = (el, x, y) => {
  tip.textContent = el.dataset.tip;
  tip.hidden = false;
  const r = tip.getBoundingClientRect();
  tip.style.left = Math.max(8, Math.min(x + 14, innerWidth - r.width - 8)) + "px";
  tip.style.top = (y + r.height + 24 > innerHeight ? y - r.height - 12 : y + 16) + "px";
};
for (const el of document.querySelectorAll("[data-tip]")) {
  el.addEventListener("pointermove", e => show(el, e.clientX, e.clientY));
  el.addEventListener("pointerleave", () => (tip.hidden = true));
  el.addEventListener("focus", () => { const r = el.getBoundingClientRect(); show(el, r.left, r.bottom - 10); });
  el.addEventListener("blur", () => (tip.hidden = true));
}

const links = [...document.querySelectorAll(".toc a")];
if (links.length) {
  const heads = links.map(a => document.querySelector(a.getAttribute("href")));
  const mark = () => {
    let i = heads.findLastIndex(h => h.getBoundingClientRect().top < 140);
    links.forEach((a, k) => a.classList.toggle("on", k === Math.max(0, i)));
  };
  addEventListener("scroll", mark, { passive: true });
  mark();
}

const buttons = [...document.querySelectorAll(".filter button")];
for (const b of buttons) b.addEventListener("click", () => {
  buttons.forEach(o => o.setAttribute("aria-pressed", o === b));
  document.querySelectorAll("[data-kind]").forEach(r => (r.hidden = b.value && r.dataset.kind !== b.value));
});

const openTask = () => {
  const task = location.hash.startsWith("#t") && document.querySelector(location.hash + " details");
  if (task) { task.open = true; task.scrollIntoView({ block: "center" }); }
};
addEventListener("hashchange", openTask);
openTask();

const boxes = [...document.querySelectorAll(".task input")];
if (boxes.length) {
  const KEY = "reinos-partidos-plano";
  let done = [];
  try { done = JSON.parse(localStorage.getItem(KEY)) || []; } catch {}
  const draw = () => {
    boxes.forEach(b => b.closest(".task").classList.toggle("done", b.checked));
    const n = boxes.filter(b => b.checked).length;
    document.querySelector("#bar").value = n / boxes.length;
    document.querySelector("#count").textContent = `${n} de ${boxes.length} tarefas concluídas`;
  };
  const save = () => {
    try { localStorage.setItem(KEY, JSON.stringify(boxes.filter(b => b.checked).map(b => b.id))); } catch {}
    draw();
  };
  boxes.forEach(b => { b.checked = done.includes(b.id); b.addEventListener("change", save); });
  document.querySelector(".reset").addEventListener("click", () => { boxes.forEach(b => (b.checked = false)); save(); });
  draw();
}
