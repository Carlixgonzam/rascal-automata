const $ = id => document.getElementById(id);
const dark = matchMedia("(prefers-color-scheme: dark)");
const words = document.body.dataset;
const none = { word: null, steps: [], verdict: "", legend: [] };
let cy, run = none, at = 0, timer = null, picked = "", request = 0;

function make(tag, text, cls = "") {
  const e = document.createElement(tag);
  e.textContent = text;
  e.className = cls;
  return e;
}

function paint() {
  const css = getComputedStyle(document.documentElement);
  const [ink, soft, line, paper, marker, figure, code] =
    ["ink", "soft", "line", "paper", "marker", "figure", "code"].map(n => css.getPropertyValue("--" + n).trim());
  cy.style()
    .selector("node").style({ color: ink, "font-family": figure, "font-weight": "normal", "background-color": paper, "border-color": ink })
    .selector('node[role = "terminal"]').style({ "font-family": code, "font-size": 13 })
    .selector("edge").style({ color: ink, "font-family": figure, "font-size": 14, "line-color": soft, "target-arrow-color": soft,
      "arrow-scale": .9, "text-wrap": "wrap", "text-background-color": paper, "text-background-opacity": 1, "text-background-padding": 2,
      "underlay-color": marker })
    .selector('edge[role = "entry"]').style({ width: 1.5, "line-color": ink, "target-arrow-color": ink })
    .selector("node.wait").style({ "border-width": 1, "border-color": line })
    .selector("node.on").style({ "background-color": marker })
    .selector("node.pick").style({ "border-width": 2.5, "border-color": ink })
    .selector("edge.took, edge.jump").style({ "line-color": ink, "target-arrow-color": ink, "underlay-opacity": 1, "underlay-padding": 4 })
    .selector("edge.jump").style({ "line-style": "dashed" })
    .update();
}

function treePositions() {
  const spots = {};
  let right = 0;
  const place = (n, depth) => {
    const below = n.outgoers("node").map(k => place(k, depth + 1));
    const half = n.outerWidth() / 2 + 9;
    const x = below.length ? (below[0] + below.at(-1)) / 2 : right + half;
    right = Math.max(right, x + half);
    spots[n.id()] = { x, y: 58 * depth };
    return x;
  };
  cy.nodes().roots().forEach(n => place(n, 0));
  return spots;
}

function placeEntry(n) {
  const { x, y } = n.position(), radius = n.width() / 2;
  const ends = n.connectedEdges('[role = "arrow"]').map(e => e.source().same(n) ? e.sourceEndpoint() : e.targetEndpoint());
  const around = (angle, d) => ({ x: x + d * Math.cos(angle), y: y + d * Math.sin(angle) });
  const free = a => Math.min(40, ...ends.map(p => Math.hypot(p.x - around(a, radius).x, p.y - around(a, radius).y)));
  const best = [1, .75, 1.25, .5].map(k => k * Math.PI).reduce((a, b) => free(b) > free(a) + 8 ? b : a);
  cy.getElementById(">" + n.id()).position(around(best, radius + 34));
}

function arrange() {
  cy.resize();
  if (cy.nodes('[role = "tree"], [role = "terminal"]').nonempty()) {
    const spots = treePositions();
    cy.nodes().positions(n => spots[n.id()]);
  } else {
    const body = cy.elements().not('[role = "entry"]');
    const width = e => Math.max(...e.data("label").split("\n").map(l => l.length));
    const longest = Math.max(0, ...cy.edges().map(width));
    const lay = rankDir => {
      const top = rankDir == "LR";
      cy.edges(":loop").forEach(e => { e.style({ "loop-direction": top ? "0deg" : "90deg", "text-margin-x": top ? 0 : 3 * width(e) }); });
      body.layout({ ...cy.options().layout, rankDir, nodeSep: top ? 56 : 40 + 7 * longest, rankSep: top ? 44 + 7 * longest : 48,
        useDagreEdgeControlPoints: true, automaticDagreEdgeStyle: true, fit: false }).run();
      cy.nodes('[initial = "yes"]').forEach(placeEntry);
      const box = cy.elements().boundingBox();
      return Math.min(cy.width() / box.w, cy.height() / box.h);
    };
    const across = lay("LR");
    if (across < .9 && lay("TB") < across * 1.15) lay("LR");
  }
  cy.edges('[role != "arrow"]').removeClass("useDagreEdgeControlPoints");
  fit();
}

function fit() {
  cy.fit(undefined, 28);
  if (cy.zoom() > 1.35) cy.zoom(1.35);
  if (cy.zoom() < .72) cy.zoom(.72);
  cy.center();
  follow();
}

function follow() {
  const now = cy.nodes(".on");
  if (now.empty()) return;
  const b = now.renderedBoundingBox(), room = 60;
  const shift = (from, to, size) => from < room ? room - from : to > size - room ? Math.max(size - room - to, room - from) : 0;
  const all = cy.elements().renderedBoundingBox();
  cy.panBy({ x: all.w > cy.width() ? shift(b.x1, b.x2, cy.width()) : 0, y: all.h > cy.height() ? shift(b.y1, b.y2, cy.height()) : 0 });
}

function pick(id) {
  picked = id;
  cy.nodes().removeClass("pick");
  if (id) cy.getElementById(id).addClass("pick");
  for (const li of document.querySelectorAll(".stack li")) li.classList.toggle("picked", !!id && li.dataset.node == id);
}

function stackOf(st) {
  const box = make("div", "", "stack");
  const items = document.createElement("ol");
  st.items.forEach((it, i) => {
    const li = make("li", $("short").checked && it.short ? it.short : it.text, i == 0 ? "top" : "");
    li.title = it.text;
    if (it.node) {
      li.dataset.node = it.node;
      li.onclick = () => pick(picked == it.node ? "" : it.node);
    }
    items.append(li);
  });
  if (st.empty == "nil" || !st.items.length) items.append(make("li", st.empty, "bottom"));
  box.append(items, make("h4", st.name));
  return box;
}

function row(m) {
  const tr = make("tr", "", m.changed ? "changed" : "");
  tr.append(make("td", m.var), make("td", m.value));
  return tr;
}

function show() {
  const s = run.steps[at], end = run.steps.length - 1;
  cy.batch(() => {
    cy.elements().removeClass("on took jump wait");
    const mark = (ids, cls) => (ids || []).forEach(id => cy.getElementById(id).addClass(cls));
    mark(s.waiting, "wait");
    mark(s.states, "on");
    mark(s.moves, "took");
    mark(s.jumps, "jump");
    if (s.shown) cy.nodes().forEach(n => { n.style("display", s.shown.includes(n.id()) ? "element" : "none"); });
  });

  $("reading").hidden = !s.tape;
  $("tape").className = s.shown ? "form" : "";
  const cells = s.tape && !s.tape.length ? ["λ"] : s.tape || [];
  $("tape").replaceChildren(...cells.map((c, i) => make("span", c, i == s.head ? "here" : s.read && i < s.head ? "read" : "")));
  $("tape").querySelector(".here")?.scrollIntoView({ block: "nearest", inline: "nearest" });

  const side = !!(s.stacks || s.memory);
  if ($("side").hidden == side) {
    $("side").hidden = !side;
    document.body.classList.toggle("wide", !!s.memory);
    arrange();
  }
  $("stacks").replaceChildren(...(s.stacks || []).map(stackOf));
  $("memoryBox").hidden = !s.memory;
  $("memory").replaceChildren(...(s.memory || []).map(row));
  $("legendBox").hidden = !run.legend.length;
  $("legend").replaceChildren(...run.legend.flatMap(l => [make("dt", l.short), make("dd", l.text)]));

  $("say").replaceChildren(...(s.configuration ? [make("p", s.configuration, "formal")] : []),
    ...s.notes.map(n => make("p", n, n.startsWith("⟨") ? "formal" : "")));
  $("result").textContent = at == end ? run.verdict : "";
  $("result").className = run.accepted ? "yes" : run.neutral ? "" : "no";
  $("scrub").max = end;
  $("scrub").value = at;
  $("at").textContent = `${words.step} ${s.index ?? at} ${words.of} ${run.total ?? end}`;
  $("change").hidden = !run.steps.some(x => x.mark);
  $("back").disabled = $("first").disabled = at == 0;
  $("next").disabled = at == end;
  pick(picked);
  follow();
}

function fail(message) {
  run = none;
  cy.elements().removeClass("on took jump wait");
  $("side").hidden = $("reading").hidden = true;
  $("say").replaceChildren(make("p", message));
  $("at").textContent = "";
  $("first").disabled = $("back").disabled = $("next").disabled = true;
}

async function start(toEnd) {
  stop();
  const mine = ++request, word = $("word").value.trim();
  try {
    const r = await (await fetch("/run?word=" + encodeURIComponent(word))).json();
    if (mine != request) return;
    if (r.error) return fail(r.error);
    if (r.graph) {
      cy.elements().remove();
      cy.add(r.graph);
      arrange();
    }
    run = { legend: [], ...r, word };
    at = toEnd ? r.steps.length - 1 : 0;
    show();
  } catch (error) {
    if (mine == request) fail(words.broken + " " + error.message);
  }
}

async function go(i) {
  if (run.word != $("word").value.trim()) return start(false);
  at = Math.min(Math.max(i, 0), run.steps.length - 1);
  show();
}

function stop() {
  clearInterval(timer);
  timer = null;
  $("play").textContent = words.play;
}

async function play() {
  if (timer) return stop();
  if (run.word != $("word").value.trim()) await start(false);
  if (!run.steps.length) return;
  if (at == run.steps.length - 1) go(0);
  $("play").textContent = words.pause;
  timer = setInterval(() => at < run.steps.length - 1 ? go(at + 1) : stop(), 700);
}

function nextChange() {
  const i = run.steps.findIndex((s, k) => k > at && s.mark);
  go(i == -1 ? run.steps.length - 1 : i);
}

const moves = { first: () => go(0), back: () => go(at - 1), next: () => go(at + 1), last: () => go(run.steps.length - 1), change: nextChange };
for (const id of ["first", "back", "next", "change"]) $(id).onclick = () => { stop(); moves[id](); };
$("run").onclick = () => start(true);
$("play").onclick = play;
$("scrub").oninput = e => { stop(); go(+e.target.value); };
$("short").onchange = () => run.steps.length && show();
$("word").oninput = () => { $("next").disabled = false; };
$("word").onkeydown = e => { if (e.key == "Enter") start(true); };
document.onkeydown = e => {
  if (e.target.matches("#word, button, #short")) return;
  const key = { ArrowLeft: "back", ArrowRight: "next", Home: "first", End: "last" }[e.key];
  if (!key && e.key != " ") return;
  e.preventDefault();
  if (!key) return play();
  stop();
  moves[key]();
};

async function open() {
  document.body.classList.toggle("panel", parent !== window);
  const read = async path => (await fetch(path)).json();
  const [graph, input] = [await read("/cytoscape"), await read("/input")];
  cy = cytoscape({ ...graph, container: $("graph") });
  paint();
  dark.onchange = paint;
  cy.on("tap", "node", e => pick(picked == e.target.id() ? "" : e.target.id()));
  cy.on("tap", e => { if (e.target === cy) pick(""); });
  $("name").textContent = input.name;
  $("word").value = input.word;
  $("word").placeholder = input.hint;
  arrange();
  let wait;
  addEventListener("resize", () => { clearTimeout(wait); wait = setTimeout(arrange, 120); });
  start(false);
}

open();
