module lang::automata::View

import Content;
import IO;
import lang::automata::Core;
import lang::automata::Grammar;
import lang::automata::Simp;
import lang::automata::Syntax;
import ParseTree;
import lang::automata::Stack;
import lang::automata::Turing;
import List;
import Map;
import Set;
import String;

str shown(str l) = l == "" ? "λ" : l;

map[str, value] vertex(str q, bool initial, bool final, str note) = ("id": q, "initial": initial, "final": final, "note": note);

map[str, value] edge(str p, str q, list[str] labels) = ("id": edgeId(p, q), "source": p, "target": q, "label": intercalate("\n", labels));

map[str, value] graph(str name, Automaton a, str word) = (
  "name": name,
  "word": word,
  "nodes": [ vertex(q, q in a.initial, q in a.final, a.notes[q] ? "") | q <- sort(a.states) ],
  "edges": [ edge(p, q, [intercalate(", ", sort({ shown(l) | <x, l, y> <- a.delta, x == p, y == q }))]) | <p, q> <- sort(a.delta<from, to>) ]
);

map[str, value] graph(str name, Pda m, str word) = (
  "name": name,
  "word": word,
  "nodes": [ vertex(q, q == m.initial, q in m.final, "") | q <- sort(m.states) ],
  "edges": [ edge(p, q, sort([ op | <x, _, _, _, y, op> <- m.delta, x == p, y == q ])) | <p, q> <- sort(m.delta<from, to>) ]
);

map[str, value] graph(str name, Tm m, str word) = (
  "name": name,
  "word": word,
  "nodes": [ vertex(q, q == m.initial, false, intercalate("", [ x.text | x <- m.code[q] ? [] ])) | q <- sort(m.code<0> + m.edges<from> + m.edges<to>) ],
  "edges": [ edge(p, q, sort([ t | <x, _, y, t> <- m.edges, x == p, y == q ])) | <p, q> <- sort(m.edges<from, to>) ]
);

str named(str q) {
  if ([p, l, t, n] := split("·", q)) {
    return "<p> -<l>-\> <t> (<l[..toInt(n)]> read)";
  }
  return q;
}

str names(set[str] qs) = intercalate(", ", sort([ named(q) | q <- qs ]));

str edgeOf(str x, str y) {
  if ([p, _, q, _] := split("·", x)) {
    return edgeId(p, q);
  }
  if ([p, _, q, _] := split("·", y)) {
    return edgeId(p, q);
  }
  return edgeId(x, y);
}

list[str] jumps(Automaton s, set[str] now) = dup([ edgeOf(p, q) | <p, "", q> <- sort(s.delta), p in now ]);

list[str] lambdaNotes(Automaton s, set[str] now)
  = [ "<named(p)>: λ leads to <names(s.delta[p, ""])>" | p <- sort(now), s.delta[p, ""] != {} ];

str move(str p, str c, set[str] qs) = qs == {} ? "<named(p)>: no move on <c>" : "<named(p)>: <c> leads to <names(qs)>";

str verdict(Automaton a, set[str] now) {
  set[str] hits = now & a.final;
  if (hits != {}) {
    return "<names(hits)> <size(hits) == 1 ? "is" : "are"> final, so the word is accepted";
  }
  return now & a.states == {} ? "no state is active, so the word is rejected" : "no active state is final, so the word is rejected";
}

map[str, value] outside(set[str] sigma, str word) {
  list[str] bad = [ c | c <- chars(word), c notin sigma ];
  return bad == [] ? () : ("error": "the symbol <bad[0]> is not in the alphabet {<intercalate(", ", sort(sigma))>}");
}

map[str, value] runOf(Automaton a, str word) {
  if (outside(a.alphabet, word) != ()) {
    return outside(a.alphabet, word);
  }
  Automaton s = expand(a);
  set[str] now = closure(s, s.initial);
  list[tuple[set[str] states, list[str] moves, list[str] jumps, list[str] notes]] steps
    = [<now, [], jumps(s, now), ["start in <names(s.initial)>"] + lambdaNotes(s, now)>];
  for (c <- chars(word)) {
    set[str] before = now;
    rel[str, str] moved = { <p, q> | <p, l, q> <- s.delta, l == c, p in before };
    now = closure(s, moved<1>);
    steps += [<now, dup([ edgeOf(p, q) | <p, q> <- sort(moved) ]), jumps(s, now),
               [ move(p, c, moved[p]) | <_, p> <- sort({ <named(p), p> | p <- before }) ] + lambdaNotes(s, now)>];
  }
  steps[size(steps) - 1].notes += [verdict(a, now)];
  bool yes = now & a.final != {};
  return (
    "verdict": yes ? "accepted" : "rejected",
    "accepted": yes,
    "steps": [ ("states": sort(steps[i].states & a.states), "moves": steps[i].moves, "jumps": steps[i].jumps,
                "notes": steps[i].notes, "tape": chars(word), "head": i, "read": true) | i <- index(steps) ]
  );
}

str stackText(list[str] s) = s == [] ? "empty" : intercalate("", s);

map[str, value] runOf(Pda m, str word) {
  if (outside(m.alphabet, word) != ()) {
    return outside(m.alphabet, word);
  }
  <yes, path, cut> = search(m, word);
  list[map[str, value]] steps = [];
  for (i <- index(path)) {
    <c, how> = path[i];
    list[str] notes = i == 0 ? ["start in <c.state> with an empty stack"] : ["<how>; the stack is now <stackText(c.stack)>"];
    list[str] moves = i == 0 ? [] : [edgeId(path[i - 1].config.state, c.state)];
    steps += [("states": [c.state], "moves": moves, "jumps": [], "notes": notes, "tape": chars(word), "head": c.at, "stack": c.stack, "read": true,
               "stacks": [("name": "stack", "empty": "empty", "items": [ cellOf(x, "", "") | x <- c.stack ])])];
  }
  str last = yes
    ? "<path[size(path) - 1].config.state> is final, the word is read and the stack is empty, so the word is accepted"
    : "no computation reads the whole word and ends in a final state with an empty stack, so the word is rejected; this is the computation that read the most";
  if (yes && cut) {
    last = "the word is accepted, but finding an accepting computation took more than <maxConfigs> configurations, so it is not shown";
  } else if (cut) {
    last += " (the search stopped after <maxConfigs> configurations)";
  }
  if (list[str] ns := steps[size(steps) - 1]["notes"]) {
    steps[size(steps) - 1]["notes"] = ns + [last];
  }
  return ("verdict": yes ? "accepted" : "rejected", "accepted": yes, "steps": steps);
}

map[str, value] runOf(map[str, Tm] machines, str name, str word) {
  Run r = simulate(machines, name, word);
  list[map[str, value]] steps = [ ("states": s.machine == name ? [s.state] : [], "moves": s.machine == name && s.edge != "" ? [s.edge] : [],
                                   "jumps": [], "notes": [(s.machine == name ? "" : "inside <s.machine>, ") + s.note],
                                   "tape": s.tape, "head": s.head, "read": false) | s <- r.snaps ];
  str v = verdict(r);
  list[str] tail = [v];
  if (size(r.snaps) > keep) {
    tail = ["intermediate machine steps omitted", v];
  }
  if (list[str] ns := steps[size(steps) - 1]["notes"]) {
    steps[size(steps) - 1]["notes"] = ns + tail;
  }
  return ("verdict": v, "accepted": v == "accepted", "steps": steps);
}

map[str, value] graph(str name, Grammar _, str word) = ("name": name, "word": word, "nodes": [], "edges": [], "direction": "TB");

map[str, value] leaf(str id, str label, bool terminal) = ("id": id, "label": label, "terminal": terminal, "initial": false, "final": false, "note": "");

map[str, value] runOf(Grammar g, str word) {
  list[str] w = tokens(g, word);
  <found, expansions, cut> = derive(g, w);
  set[str] ns = nonterminals(g);
  list[map[str, value]] nodes = [leaf("n0", g.axiom, false)];
  list[map[str, value]] edges = [];
  list[str] ids = ["n0"];
  list[str] shown = ["n0"];
  Form form = [g.axiom];
  list[map[str, value]] steps = [("states": ["n0"], "moves": [], "jumps": [], "shown": shown, "tape": form, "head": 0, "read": false,
                                  "notes": ["start from <g.axiom>"])];
  for (<before, at, rhs> <- expansions) {
    list[str] born = [ "n<size(nodes) + j>" | j <- index(rhs == [] ? ["λ"] : rhs) ];
    nodes += [ leaf(born[j], rhs == [] ? "λ" : rhs[j], rhs == [] || rhs[j] notin ns) | j <- index(born) ];
    edges += [ edge(ids[at], b, []) | b <- born ];
    list[str] moves = [ edgeId(ids[at], b) | b <- born ];
    ids = ids[..at] + (rhs == [] ? [] : born) + ids[at + 1..];
    form = before[..at] + rhs + before[at + 1..];
    shown += born;
    int next = leftmost(g, form);
    steps += [("states": next == -1 ? [] : [ids[next]], "moves": moves, "jumps": [], "shown": shown, "tape": form == [] ? ["λ"] : form,
               "head": next, "read": false, "notes": ["<before[at]> -\> <sentence(rhs)>", "<sentence(form)>"])];
  }
  str verdict = found ? "derived in <size(expansions)> steps" : (cut ? "in the language" : "not derived");
  str last = found
    ? "this is a leftmost derivation of the word in <size(expansions)> steps"
    : (cut ? "the grammar derives this word, but no leftmost derivation was found within <maxForms> sentential forms" : "the grammar cannot derive this word");
  if (list[str] ns2 := steps[size(steps) - 1]["notes"]) {
    steps[size(steps) - 1]["notes"] = ns2 + [last];
  }
  return ("verdict": verdict, "accepted": found || cut, "steps": steps,
          "graph": ("name": "", "word": word, "nodes": nodes, "edges": edges, "direction": "TB"));
}

map[str, value] cellOf(str full, str abbr, str where) = ("text": full, "short": abbr, "node": where);

str nid(Tree t) = "t<t.src.offset>_<t.src.length>";

alias Drawing = tuple[list[map[str, value]] nodes, list[map[str, value]] edges];

@synopsis{The abstract syntax tree of a SIMP program, as in the slides: operators are inner nodes, and numbers, reads and locations are leaves.}
Drawing ast(Tree t0) {
  Tree t = strip(t0);
  str id = nid(t);
  str label = text(t);
  list[Tree] kids = [];
  list[str] vars = [];
  if (Cmd x := t) {
    if (x is assign) {
      label = ":=";
      vars = ["<x.var>"];
      kids = [x.e];
    } else if (x is seq) {
      label = ";";
      kids = [x.first, x.second];
    } else if (x is cond) {
      label = "if";
      kids = [x.condition, x.yes, x.no];
    } else if (x is loop) {
      label = "while";
      kids = [x.condition, x.body];
    }
  } else if (Exp x := t, !(x is lit || x is deref)) {
    label = opOf(x);
    kids = [x.lhs, x.rhs];
  } else if (BExp x := t) {
    if (x is compare) {
      label = "<x.op>";
      kids = [x.lhs, x.rhs];
    } else if (x is neg) {
      label = "¬";
      kids = [x.arg];
    } else if (x is conj) {
      label = "∧";
      kids = [x.lhs, x.rhs];
    }
  }
  list[map[str, value]] nodes = [leaf(id, label, kids == [] && vars == [])];
  list[map[str, value]] edges = [];
  for (v <- vars) {
    nodes += [leaf(id + "v", v, true)];
    edges += [edge(id, id + "v", [])];
  }
  for (k <- kids) {
    Drawing sub = ast(k);
    edges += [edge(id, nid(strip(k)), [])];
    nodes += sub.nodes;
    edges += sub.edges;
  }
  return <nodes, edges>;
}

map[str, value] graph(str name, Prog g, str word) {
  Drawing d = ast(g.body);
  return ("name": name, "word": word == "" ? memoryInput(g.memory) : word, "nodes": d.nodes, "edges": d.edges, "direction": "TB",
          "placeholder": "memory, as in l = 4, fac = 1");
}

str letter(Tree t, Tree whole) {
  if (t == whole) {
    return "P";
  }
  if (Cmd x := t) {
    return x is loop ? "W" : "C";
  }
  if (BExp _ := t) {
    return "B";
  }
  return "E";
}

@synopsis{Short abbrs, as in the tutoring, for the long pieces of program that appear on the stacks: P for the program, W for loops, C for commands, B for conditions and E for expressions.}
tuple[map[str, str] abbrs, list[map[str, value]] legend] shortNames(list[Shot] shots, Tree whole) {
  map[str, str] abbrs = ();
  map[str, int] count = ();
  list[map[str, value]] legend = [];
  for (Shot s <- shots) {
    for (Tree t <- [ t | item(Tree t) <- s.conf.c ] + [ t | frag(Tree t) <- s.conf.r ], nid(t) notin abbrs, size(text(t)) > 12) {
      str l = letter(t, whole);
      count[l] = (count[l] ? 0) + 1;
      abbrs[nid(t)] = l == "P" ? "P" : "<l><count[l]>";
      legend += [("short": abbrs[nid(t)], "text": text(t))];
    }
  }
  return <abbrs, legend>;
}

map[str, value] cellOf(item(Tree t), map[str, str] abbrs) = cellOf(text(t), abbrs[nid(t)] ? "", nid(t));
map[str, value] cellOf(mark(str op, Tree from), map[str, str] _) = cellOf(op, "", nid(from));
map[str, value] cellOf(frag(Tree t), map[str, str] abbrs) = cellOf(text(t), abbrs[nid(t)] ? "", nid(t));
default map[str, value] cellOf(Val v, map[str, str] _) = cellOf(text(v), "", "");

str nodeOf(item(Tree t)) = nid(t);
str nodeOf(mark(_, Tree from)) = nid(from);

map[str, value] runOf(Prog g, str word) {
  <given, problem> = trim(word) == "" ? <(), ""> : readMemory(word);
  if (problem != "") {
    return ("error": problem);
  }
  Trace t = evaluate(g, g.memory + given);
  Tree whole = strip(g.body);
  <abbrs, legend> = shortNames(t.shots, whole);
  list[map[str, value]] steps = [];
  for (i <- index(t.shots)) {
    Shot sh = t.shots[i];
    Conf k = sh.conf;
    str rule = sh.rule;
    str note = sh.note;
    str changed = sh.changed;
    list[str] onTop = k.c == [] ? [] : [nodeOf(k.c[0])];
    steps += [(
      "states": onTop, "waiting": [ nodeOf(x) | x <- (k.c == [] ? [] : k.c[1..]) ], "moves": [], "jumps": [],
      "notes": [ n | n <- [rule, note], n != "" ], "read": false, "mark": changed != "",
      "stacks": [("name": "control stack c", "empty": "nil", "items": [ cellOf(x, abbrs) | x <- k.c ]),
                 ("name": "result stack r", "empty": "nil", "items": [ cellOf(v, abbrs) | v <- k.r ])],
      "memory": [ ("var": x, "value": "<k.m[x]>", "changed": x == changed) | x <- sort(domain(k.m)) ],
      "configuration": confText(k), "index": i == size(t.shots) - 1 && t.steps >= keepShots ? t.steps : i
    )];
  }
  list[str] tail = [outcome(t)];
  if (t.steps > keepShots) {
    tail = ["intermediate configurations omitted"] + tail;
  }
  if (list[str] ns := steps[size(steps) - 1]["notes"]) {
    steps[size(steps) - 1]["notes"] = ns + tail;
  }
  return ("verdict": t.error == "" ? memoryText(t.last.m) : "error", "accepted": t.error == "", "steps": steps, "total": t.steps, "legend": legend);
}

Content view(str name, Prog g, str word = "")
  = window(name, graph(name, g, word), map[str, value] (str w) { return runOf(g, w); });

Response (Request) server(map[str, value] shape, map[str, value] (str) runner) {
  Response reply(get(/^\/automaton/)) = jsonResponse(ok(), (), shape);
  Response reply(get(/^\/run/, parameters = ps)) = jsonResponse(ok(), (), runner(ps["word"] ? ""));
  Response reply(get(/^\/lib\/<file:[a-z\-]+\.js>$/)) = response(getResource("automata-<file>"));
  default Response reply(get(_)) = response(getResource("automata-view.html"));
  return reply;
}

Content window(str name, map[str, value] shape, map[str, value] (str) runner)
  = content("automaton-<name>", server(shape, runner), title = name, viewColumn = -2);

Content view(str name, Automaton a, str word = "")
  = window(name, graph(name, a, word), map[str, value] (str w) { return runOf(a, w); });

Content view(str name, Pda m, str word = "")
  = window(name, graph(name, m, word), map[str, value] (str w) { return runOf(m, w); });

Content view(str name, Grammar g, str word = "")
  = window(name, graph(name, g, word), map[str, value] (str w) { return runOf(g, w); });

Content view(map[str, Tm] machines, str name, str word = "")
  = window(name, graph(name, machines[name], word), map[str, value] (str w) { return runOf(machines, name, w); });
