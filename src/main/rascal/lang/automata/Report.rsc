module lang::automata::Report

import lang::automata::Build;
import lang::automata::Core;
import lang::automata::Grammar;
import lang::automata::Simp;
import lang::automata::Stack;
import lang::automata::Syntax;
import lang::automata::Turing;
import List;
import Set;
import util::Maybe;

str quote(str w) = "\"<w>\"";

str describe(Automaton a) = "<isDfa(a) ? "DFA" : "NFA">, <size(a.states)> states";

str verdict(Automaton a, str w) = accepts(a, w) ? "accepted" : "rejected";

bool same(Automaton a, Automaton b) = counterexample(a, b) == nothing();

str compare(str x, str y, Automaton a, Automaton b) {
  if (just(str w) := counterexample(a, b)) {
    return accepts(a, w)
      ? "different: <x> accepts <quote(w)> and <y> rejects it"
      : "different: <x> rejects <quote(w)> and <y> accepts it";
  }
  return "equal";
}

str marks(Automaton a, str q) = (q in a.initial ? "→" : " ") + (q in a.final ? "*" : " ");

str note(Automaton a, str q) = q in a.notes ? "   <a.notes[q]>" : "";

list[str] table(Automaton a)
  = [ "<marks(a, q)> <q><note(a, q)>" | q <- sort(a.states) ]
  + [ "<p> -<l == "" ? "λ" : l>-\> <q>" | <p, l, q> <- sort(a.delta) ];

str describe(Pda m) = "PDA, <size(m.states)> states";

str describe(Tm m) = "TM, <size(statesOf(m))> nodes";

list[str] table(Pda m)
  = [ "<q == m.initial ? "→" : " "><q in m.final ? "*" : " "> <q>" | q <- sort(m.states) ]
  + [ "<p> -<op>-\> <q>" | <p, _, _, _, q, op> <- sort(m.delta) ];

list[str] table(Tm m)
  = [ "<q == m.initial ? "→" : " "> <q>: <intercalate("", [ x.text | x <- m.code[q] ? [] ])>" | q <- sort(statesOf(m)) ]
  + [ t == "" ? "<p> -\> <q>" : "<p> -<t>-\> <q>" | <p, _, q, t> <- sort(m.edges) ];

public int quickSteps = 20000;
public int quickForms = 20000;

@synopsis{The result of running w on the definition e. With quick, Turing machines and grammar searches get a smaller budget, so that results shown while typing stay fast.}
str outcomeOf(Model m, Expr e, str w, bool quick = false) {
  str x = "<e>";
  if (x in m.grammars) {
    return derivation(m.grammars[x], w, limit = quick ? quickForms : maxForms);
  }
  if (x in m.pdas) {
    return accepts(m.pdas[x], w) ? "accepted" : "rejected";
  }
  if (x in m.tms) {
    Run r = simulate(m.tms, x, w, limit = quick ? quickSteps : maxSteps);
    if (quick && r.steps >= r.budget) {
      return "error: the machine ran for more than <r.budget> steps here; Show runs it for up to <maxSteps>";
    }
    return verdict(r);
  }
  return verdict(eval(e, m.defs), w);
}

str outcomeOf(start[Program] p, Expr e, str w) = outcomeOf(modelOf(p), e, w);

str execOutcome(Model m, Decl d, bool quick = false) {
  Prog g = m.simps["<d.name>"];
  return outcome(evaluate(g, startMemory(g, d), limit = quick ? quickSteps : maxSimpSteps));
}

str describe(Prog g) = "SIMP program, starting memory <memoryText(g.memory)>";

public int shownConfs = 200;

@synopsis{The configurations of a run, one per line, as written in the slides.}
list[str] table(Prog g) {
  Trace t = evaluate(g, g.memory);
  list[str] rows = [ "<i>: <confText(t.shots[i].conf)>" | i <- index(t.shots), i < shownConfs ];
  if (size(t.shots) > shownConfs) {
    rows += ["... <t.steps - shownConfs + 1> more steps"];
  }
  return rows + [outcome(t)];
}

list[str] showOf(Model m, Expr e) {
  str x = "<e>";
  if (x in m.simps) {
    return [describe(m.simps[x])] + table(m.simps[x]);
  }
  if (x in m.grammars) {
    return [describe(m.grammars[x])] + table(m.grammars[x]);
  }
  if (x in m.pdas) {
    return [describe(m.pdas[x])] + table(m.pdas[x]);
  }
  if (x in m.tms) {
    return [describe(m.tms[x])] + table(m.tms[x]);
  }
  Automaton a = eval(e, m.defs);
  return [describe(a)] + table(a);
}

list[str] showOf(start[Program] p, Expr e) = showOf(modelOf(p), e);

str derivation(Grammar g, str w, int limit = maxForms) {
  <found, steps, cut> = derive(g, tokens(g, w), limit = limit);
  if (found) {
    return "derived in <size(steps)> <size(steps) == 1 ? "step" : "steps">";
  }
  return cut ? "the word is in the language, but no leftmost derivation was found within <limit> sentential forms" : "not derived";
}

str describe(Grammar g) = "grammar, <size(g.rules)> rules";

list[str] table(Grammar g)
  = [ "<n> -\> <intercalate(" | ", [ sentence(rhs) | <m, rhs> <- g.rules, m == n ])>" | n <- dup(g.rules.lhs) ];
