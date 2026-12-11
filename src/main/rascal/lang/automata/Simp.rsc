module lang::automata::Simp

import lang::automata::Syntax;
import List;
import Map;
import ParseTree;
import Set;
import String;

@synopsis{The abstract machine of the operational semantics slides: a configuration ⟨c, r, m⟩ has a control stack c, a result stack r and a memory m.}
data Task = item(Tree t) | mark(str op, Tree from);

data Val = number(int n) | bv(bool b) | place(str l) | frag(Tree t);

alias Memory = map[str, int];

alias Conf = tuple[list[Task] c, list[Val] r, Memory m];

data Outcome = moved(Conf next, str rule, str note, str changed) | stuck(str why);

data Shot = shot(Conf conf, str rule, str note, str changed);

alias Trace = tuple[list[Shot] shots, int steps, str error, Conf last];

data Prog = prog(Tree body, Memory memory);

public int maxSimpSteps = 100000;
public int keepShots = 3000;

Tree strip(Tree t) {
  if (Cmd c := t, (Cmd) `(<Cmd x>)` := c) {
    return strip(x);
  }
  if (Exp e := t, (Exp) `(<Exp x>)` := e) {
    return strip(x);
  }
  if (BExp b := t, (BExp) `(<BExp x>)` := b) {
    return strip(x);
  }
  return t;
}

str text(Tree t) = trim(visit ("<t>") { case /[\ \t\r\n]+/ => " " });

str text(item(Tree t)) = text(t);
str text(mark(str op, _)) = op;

str text(number(int n)) = "<n>";
str text(bv(bool b)) = b ? "True" : "False";
str text(place(str l)) = l;
str text(frag(Tree t)) = text(t);

str memoryText(Memory m) = "{<intercalate(", ", [ "<x> ↦ <m[x]>" | x <- sort(domain(m)) ])>}";

str stackText(list[str] xs) = xs == [] ? "nil" : intercalate(" · ", xs + ["nil"]);

str confText(Conf k) = "⟨<stackText([ text(i) | i <- k.c ])>, <stackText([ text(v) | v <- k.r ])>, <memoryText(k.m)>⟩";

Memory memoryOf(Tree binds) = ( "<b.var>" : toInt("<b.val>") | /Bind b := binds );

int arith("+", int a, int b) = a + b;
int arith("-", int a, int b) = a - b;
int arith("*", int a, int b) = a * b;
int arith("/", int a, int b) = a / b;

bool relation("\>", int a, int b) = a > b;
bool relation("\<", int a, int b) = a < b;
bool relation("=", int a, int b) = a == b;

str opOf(Exp e) = e is add ? "+" : (e is sub ? "-" : (e is mul ? "*" : "/"));

Outcome stepItem(Tree t, list[Task] c, list[Val] r, Memory m) {
  if (Cmd x := t) {
    if (x is assign) {
      return moved(<[item(strip(x.e)), mark(":=", x)] + c, [place("<x.var>")] + r, m>,
        "⟨l := E · c, r, m⟩ → ⟨E · := · c, l · r, m⟩",
        "split: evaluate <text(x.e)> first, and keep the location <x.var> on the result stack", "");
    }
    if (x is seq) {
      return moved(<[item(strip(x.first)), item(strip(x.second))] + c, r, m>,
        "⟨(C1; C2) · c, r, m⟩ → ⟨C1 · C2 · c, r, m⟩",
        "split: a sequence runs from left to right", "");
    }
    if (x is cond) {
      return moved(<[item(strip(x.condition)), mark("if", x)] + c, [frag(strip(x.yes)), frag(strip(x.no))] + r, m>,
        "⟨(if B then C1 else C2) · c, r, m⟩ → ⟨B · if · c, C1 · C2 · r, m⟩",
        "split: evaluate the condition, and keep both branches on the result stack", "");
    }
    if (x is loop) {
      return moved(<[item(strip(x.condition)), mark("while", x)] + c, [frag(strip(x.condition)), frag(strip(x.body))] + r, m>,
        "⟨(while B do C) · c, r, m⟩ → ⟨B · while · c, B · C · r, m⟩",
        "split: evaluate the condition, and keep the condition and the body on the result stack", "");
    }
    return moved(<c, r, m>, "⟨skip · c, r, m⟩ → ⟨c, r, m⟩", "skip does nothing", "");
  }
  if (Exp x := t) {
    if (x is lit) {
      return moved(<c, [number(toInt("<x.n>"))] + r, m>, "⟨n · c, r, m⟩ → ⟨c, n · r, m⟩", "compute: the number <x.n> goes to the result stack", "");
    }
    if (x is deref) {
      str l = "<x.var>";
      if (l notin m) {
        return stuck("<l> has no value in the memory <memoryText(m)>");
      }
      return moved(<c, [number(m[l])] + r, m>, "⟨!l · c, r, m⟩ → ⟨c, n · r, m⟩ if m(l) = n",
        "compute: read <l> in the memory as it is now, <m[l]>, and put it on the result stack", "");
    }
    return moved(<[item(strip(x.lhs)), item(strip(x.rhs)), mark(opOf(x), x)] + c, r, m>,
      "⟨E1 op E2 · c, r, m⟩ → ⟨E1 · E2 · op · c, r, m⟩",
      "split: evaluate <text(x.lhs)>, then <text(x.rhs)>, then apply <opOf(x)>", "");
  }
  if (BExp x := t) {
    if (x is truth) {
      return moved(<c, [bv("<x.t>" == "true")] + r, m>, "⟨b · c, r, m⟩ → ⟨c, b · r, m⟩", "compute: the constant goes to the result stack", "");
    }
    if (x is compare) {
      return moved(<[item(strip(x.lhs)), item(strip(x.rhs)), mark("<x.op>", x)] + c, r, m>,
        "⟨E1 bop E2 · c, r, m⟩ → ⟨E1 · E2 · bop · c, r, m⟩",
        "split: evaluate <text(x.lhs)>, then <text(x.rhs)>, then compare with <x.op>", "");
    }
    if (x is neg) {
      return moved(<[item(strip(x.arg)), mark("¬", x)] + c, r, m>, "⟨¬B · c, r, m⟩ → ⟨B · ¬ · c, r, m⟩", "split: evaluate <text(x.arg)>, then negate it", "");
    }
    return moved(<[item(strip(x.lhs)), item(strip(x.rhs)), mark("∧", x)] + c, r, m>,
      "⟨B1 ∧ B2 · c, r, m⟩ → ⟨B1 · B2 · ∧ · c, r, m⟩", "split: evaluate both sides, then apply ∧", "");
  }
  return stuck("the machine cannot run <text(t)>");
}

Outcome stepMark(str op, Tree from, list[Task] c, list[Val] r, Memory m) {
  if (op in {"+", "-", "*", "/"}) {
    if ([number(int n2), number(int n1), *rest] := r) {
      if (op == "/" && n2 == 0) {
        return stuck("<n1> / 0 divides by zero");
      }
      int n = arith(op, n1, n2);
      return moved(<c, [number(n)] + rest, m>, "⟨op · c, n2 · n1 · r, m⟩ → ⟨c, n · r, m⟩ if n1 op n2 = n",
        "compute: take <n2> and <n1> from the result stack and put <n1> <op> <n2> = <n>", "");
    }
    return stuck("<op> needs two numbers on top of the result stack");
  }
  if (op in {"\>", "\<", "="}) {
    if ([number(int n2), number(int n1), *rest] := r) {
      bool b = relation(op, n1, n2);
      return moved(<c, [bv(b)] + rest, m>, "⟨bop · c, n2 · n1 · r, m⟩ → ⟨c, b · r, m⟩ if n1 bop n2 = b",
        "compute: <n1> <op> <n2> is <text(bv(b))>", "");
    }
    return stuck("<op> needs two numbers on top of the result stack");
  }
  if (op == "¬") {
    if ([bv(bool b), *rest] := r) {
      return moved(<c, [bv(!b)] + rest, m>, "⟨¬ · c, b · r, m⟩ → ⟨c, (not b) · r, m⟩", "compute: not <text(bv(b))> is <text(bv(!b))>", "");
    }
    return stuck("¬ needs a boolean on top of the result stack");
  }
  if (op == "∧") {
    if ([bv(bool b2), bv(bool b1), *rest] := r) {
      return moved(<c, [bv(b1 && b2)] + rest, m>, "⟨∧ · c, b2 · b1 · r, m⟩ → ⟨c, b · r, m⟩ if b1 ∧ b2 = b",
        "compute: <text(bv(b1))> ∧ <text(bv(b2))> is <text(bv(b1 && b2))>", "");
    }
    return stuck("∧ needs two booleans on top of the result stack");
  }
  if (op == ":=") {
    if ([number(int n), place(str l), *rest] := r) {
      return moved(<c, rest, m + (l : n)>, "⟨:= · c, n · l · r, m⟩ → ⟨c, r, m[l ↦ n]⟩",
        "store: <l> now holds <n> in the memory", l);
    }
    return stuck(":= needs a number and a location on top of the result stack");
  }
  if (op == "if") {
    if ([bv(bool b), frag(Tree yes), frag(Tree no), *rest] := r) {
      return b
        ? moved(<[item(yes)] + c, rest, m>, "⟨if · c, True · C1 · C2 · r, m⟩ → ⟨C1 · c, r, m⟩", "decide: the condition is True, so run <text(yes)>", "")
        : moved(<[item(no)] + c, rest, m>, "⟨if · c, False · C1 · C2 · r, m⟩ → ⟨C2 · c, r, m⟩", "decide: the condition is False, so run <text(no)>", "");
    }
    return stuck("if needs a boolean and two commands on top of the result stack");
  }
  if (op == "while") {
    if ([bv(bool b), frag(_), frag(Tree body), *rest] := r) {
      return b
        ? moved(<[item(body), item(from)] + c, rest, m>, "⟨while · c, True · B · C · r, m⟩ → ⟨C · (while B do C) · c, r, m⟩",
            "decide: the condition is True, so run the body and then the whole loop again", "")
        : moved(<c, rest, m>, "⟨while · c, False · B · C · r, m⟩ → ⟨c, r, m⟩", "decide: the condition is False, so the loop ends", "");
    }
    return stuck("while needs a boolean, a condition and a body on top of the result stack");
  }
  return stuck("unknown operation <op>");
}

Outcome step(Conf k) {
  if ([item(Tree t), *c] := k.c) {
    return stepItem(t, c, k.r, k.m);
  }
  if ([mark(str op, Tree from), *c] := k.c) {
    return stepMark(op, from, c, k.r, k.m);
  }
  return stuck("the control stack is empty");
}

Trace evaluate(Prog p, Memory m, int limit = maxSimpSteps) {
  Conf k = <[item(strip(p.body))], [], m>;
  list[Shot] shots = [shot(k, "", "start: the program is the only item on the control stack, and the result stack is empty", "")];
  int steps = 0;
  while (k.c != []) {
    if (steps >= limit) {
      return finish(shots, steps, "the machine ran for more than <limit> steps", k);
    }
    switch (step(k)) {
      case moved(Conf next, str rule, str note, str changed): {
        k = next;
        steps += 1;
        if (size(shots) < keepShots) {
          shots += [shot(k, rule, note, changed)];
        }
      }
      case stuck(str why): {
        return finish(shots, steps, why, k);
      }
    }
  }
  if (k.r != []) {
    return finish(shots, steps, "the control stack is empty, but the result stack still has <stackText([ text(v) | v <- k.r ])>", k);
  }
  return finish(shots, steps, "", k);
}

Trace finish(list[Shot] shots, int steps, str error, Conf k) {
  if (steps >= keepShots) {
    shots += [shot(k, "", "final configuration after <steps> steps", "")];
  }
  return <shots, steps, error, k>;
}

str outcome(Trace t) = t.error == ""
  ? "⟨nil, nil, <memoryText(t.last.m)>⟩ after <t.steps> <t.steps == 1 ? "step" : "steps">"
  : "error at step <t.steps>: <t.error>";

@synopsis{Reads a memory such as "l = 4, fac = 1"; the error text is not empty when the input does not have that form.}
tuple[Memory m, str error] readMemory(str input) {
  Memory m = ();
  for (part <- split(",", input), trim(part) != "") {
    if (/^\s*<x:[A-Za-z_][A-Za-z0-9_]*>\s*=\s*<n:-?[0-9]+>\s*$/ := part) {
      m[x] = toInt(n);
    } else {
      return <(), "write the memory as l = 4, fac = 1; <trim(part)> does not have that form">;
    }
  }
  return <m, "">;
}

str memoryInput(Memory m) = intercalate(", ", [ "<x> = <m[x]>" | x <- sort(domain(m)) ]);

set[str] reads(Tree body) = { "<x.var>" | /Exp x := body, x is deref };

set[str] writes(Tree body) = { "<x.var>" | /Cmd x := body, x is assign };
