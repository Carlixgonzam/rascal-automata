module lang::automata::Tests

import lang::automata::Build;
import lang::automata::Check;
import lang::automata::Core;
import lang::automata::Grammar;
import lang::automata::Main;
import lang::automata::Report;
import lang::automata::Simp;
import lang::automata::Stack;
import lang::automata::Syntax;
import lang::automata::Turing;
import lang::automata::View;
import Exception;
import Message;
import ParseTree;
import Set;
import util::Maybe;

map[str, Automaton] defsOf(str text) = env(load(text, |memory:///test.auto|));

set[str] errors(str text) = { msg.msg | msg <- check(load(text, |memory:///test.auto|)), msg is error };

Maybe[str] diffOf(str text, str a, str b) {
  map[str, Automaton] defs = defsOf(text);
  return counterexample(defs[a], defs[b]);
}

str course = "dfa Has01
             '  start Just1
             '  final Read01
             '  Just1 -1-\> Just1
             '  Just1 -0-\> Read0
             '  Read0 -0-\> Read0
             '  Read0 -1-\> Read01
             '  Read01 -0, 1-\> Read01
             'nfa End0Or1
             '  start A
             '  final D
             '  A -λ-\> B
             '  A -λ-\> C
             '  B -1-\> D
             '  C -0, 1-\> C
             '  C -0-\> D
             'regex Has01Re = (0 | 1)*01(0 | 1)*
             'regex End0Or1Re = (0 | 1)*0 | 1
             'nfa Blocks
             '  start E
             '  final E
             '  E -ab, aab, aba-\> E
             'regex BlocksRe = (ab | aab | aba)*
             'nfa SlideBlocks
             '  start E
             '  final C
             '  A -λ-\> C
             '  A -a-\> D
             '  D -λ-\> C
             '  C -λ-\> E
             '  E -a, b-\> E
             '  E -b-\> A
             'nfa Slide59
             '  start 0
             '  final 1, 2, 3
             '  0 -0, 1-\> 0
             '  0 -0-\> 1
             '  0 -1-\> 2
             '  2 -0, 1-\> 3
             'nfa Fixed59
             '  start 0, 4
             '  final 1, 3, 4
             '  0 -0, 1-\> 0
             '  0 -0-\> 1
             '  0 -1-\> 2
             '  2 -0, 1-\> 3
             '  4 -1-\> 3
             'regex Not01 = λ | 0 | 1 | (0 | 1)*(0 | 1(0 | 1))
             'regex Slide59Re = 0 | 1 | (0 | 1)*(0 | 1(0 | 1))
             'regex Odd0Even1 = 0((0 | 1)(0 | 1))* | 1(0 | 1)((0 | 1)(0 | 1))*
             'regex Slide7 = (0((0 | 1)(0 | 1))*) | (1(0 | 1)*)
             'dfa Odd
             '  start E
             '  final O
             '  E -0, 1-\> O
             '  O -0, 1-\> E
             'dfa Even1
             '  start E
             '  final E
             '  E -0-\> E
             '  E -1-\> O
             '  O -0-\> O
             '  O -1-\> E
             'Union = union(Odd, Even1)
             'Inter = intersection(Odd, Even1)
             'Diff = difference(Odd, Even1)
             'Min = minimize(End0Or1)
             'Twice = complement(complement(Has01))
             '";

test bool noErrors() = errors(course) == {};

test bool runDfa() {
  Automaton a = defsOf(course)["Has01"];
  return accepts(a, "01") && accepts(a, "1101") && !accepts(a, "") && !accepts(a, "1110");
}

test bool closureOfA() = closure(defsOf(course)["End0Or1"], {"A"}) == {"A", "B", "C"};

test bool subsets() {
  Automaton dfa = determinize(defsOf(course)["End0Or1"]);
  return dfa.initial == {"{A, B, C}"} && <"{A, B, C}", "0", "{C, D}"> in dfa.delta && <"{C, D}", "1", "{C}"> in dfa.delta;
}

test bool reMatchesDfa() = diffOf(course, "Has01", "Has01Re") == nothing();

test bool reMatchesNfa() = diffOf(course, "End0Or1", "End0Or1Re") == nothing();

test bool wordLabels() = diffOf(course, "Blocks", "BlocksRe") == nothing();

test bool slideBlocks() = diffOf(course, "SlideBlocks", "BlocksRe") == just("") && accepts(defsOf(course)["SlideBlocks"], "b");

test bool slide59() = diffOf(course, "Slide59", "Not01") == just("") && accepts(defsOf(course)["Slide59"], "01");

test bool fixed59() = diffOf(course, "Fixed59", "Not01") == nothing();

test bool slide59Re() = diffOf(course, "Slide59Re", "Not01") == just("");

test bool slide7() = diffOf(course, "Slide7", "Odd0Even1") == just("1");

test bool products() {
  map[str, Automaton] defs = defsOf(course);
  list[str] names = ["Union", "Inter", "Diff"];
  return [ accepts(defs[name], "01011100") | name <- names ] == [true, false, false]
      && [ accepts(defs[name], "1101001") | name <- names ] == [true, true, false]
      && [ accepts(defs[name], "11110100") | name <- names ] == [false, false, false];
}

test bool minSame() = diffOf(course, "Min", "End0Or1") == nothing();

test bool minSize() = size(defsOf(course)["Min"].states) == 3;

test bool twice() = diffOf(course, "Twice", "Has01") == nothing();

test bool renamed() {
  Automaton dfa = determinize(defsOf(course)["End0Or1"]);
  Automaton r = rename(dfa);
  return counterexample(dfa, r) == nothing() && r.initial == {"q0"};
}

test bool shortest() {
  str text = "regex A = (0 | 1)*00(0 | 1)*
             'regex B = 000*";
  return diffOf(text, "A", "B") == just("001");
}

test bool partialDiff() {
  str text = "dfa Odd
             '  start E
             '  final O
             '  E -0, 1-\> O
             '  O -0, 1-\> E
             'dfa Zeros
             '  start Z
             '  final Z
             '  Z -0-\> Z
             'D = difference(Odd, Zeros)";
  Automaton d = defsOf(text)["D"];
  return accepts(d, "1") && !accepts(d, "0");
}

test bool notDfa() {
  str text = "dfa X
             '  start P
             '  final Q
             '  P -0-\> Q
             '  P -0-\> P
             '";
  return errors(text) == {"P already goes to Q with 0, so this is not a DFA"};
}

test bool lambdaDfa() {
  str text = "dfa X
             '  start P
             '  final Q
             '  P -λ-\> Q
             '";
  return errors(text) == {"a DFA cannot have λ transitions; declare it as nfa"};
}

test bool badSymbol() = errors("regex R over {a, b} = a(c | b)*") == {"the symbol c is not in the alphabet {a, b}"};

test bool undefined() = errors("M = minimize(Missing)") == {"Missing is not defined"};

test bool badArity() {
  str text = "dfa X
             '  start P
             '  final P
             '  P -0-\> P
             'U = union(X)";
  return errors(text) == {"union takes two automata, not 1"};
}

test bool lambdaLoop() {
  Automaton a = automaton({"1"}, {"A", "B", "C"}, {"A"}, {"C"}, {<"A", "", "B">, <"B", "", "A">, <"B", "1", "C">});
  return accepts(a, "1") && !accepts(a, "") && !accepts(a, "11");
}

str easy = "nfa N   // ends in 0 or is 1
           '  start A
           '  final D
           '  A -\> B, C
           '  B -1-\> D
           '  C -0,1-\> C
           '  C -0-\> D
           'regex R = (0|1)*0 | 1
           'check N = R
           'run N λ, \"10\"
           '";

test bool easySyntax() = errors(easy) == {} && defsOf(easy)["N"].alphabet == {"0", "1"} && diffOf(easy, "N", "R") == nothing();

test bool lambdaWord() = !accepts(defsOf(easy)["N"], wordOf([ w | /Word w := load(easy, |memory:///e.auto|) ][0]));

test bool twoTargetsInDfa() {
  str text = "dfa X
             '  start P
             '  final Q
             '  P -0-\> P, Q
             '";
  return errors(text) == {"P already goes to P with 0, so this is not a DFA"};
}

test bool jumpInDfa() {
  str text = "dfa X
             '  start P
             '  final Q
             '  P -\> Q
             '";
  return errors(text) == {"a DFA cannot have λ transitions; declare it as nfa"};
}

test bool noStart() {
  str text = "dfa X
             '  final Q
             '  P -0-\> Q
             '";
  return errors(text) == {"X has no start state; add a line such as: start P"};
}

test bool wordOutsideAlphabet() = "the symbol 2 of this word is not in the alphabet {0, 1}" in errors(easy + "run N \"2\"\n");

list[map[str, value]] stepsOf(str name, str word) {
  if (list[map[str, value]] steps := runOf(defsOf(course)[name], word)["steps"]) {
    return steps;
  }
  return [];
}

test bool traceOfEnd0Or1() {
  list[map[str, value]] s = stepsOf("End0Or1", "10");
  return s[0]["states"] == ["A", "B", "C"]
      && s[0]["notes"] == ["start in A", "A: λ leads to B, C"]
      && s[0]["jumps"] == ["A→B", "A→C"]
      && s[1]["moves"] == ["B→D", "C→C"]
      && s[1]["notes"] == ["A: no move on 1", "B: 1 leads to D", "C: 1 leads to C"]
      && s[2]["notes"] == ["C: 0 leads to C, D", "D: no move on 0", "D is final, so the word is accepted"];
}

test bool traceInsideALabel() {
  list[map[str, value]] s = stepsOf("Blocks", "ab");
  return s[1]["states"] == [] && s[1]["moves"] == ["E→E"]
      && s[2]["notes"] == ["E -aab-\> E (a read): no move on b", "E -ab-\> E (a read): b leads to E",
                           "E -aba-\> E (a read): b leads to E -aba-\> E (ab read)", "E is final, so the word is accepted"];
}

test bool traceOfEmptyWord() = stepsOf("Has01", "")[0]["notes"] == ["start in Just1", "no active state is final, so the word is rejected"];

Pda pdaOf(str text, str name) = pdas(load(text, |memory:///p.auto|))[name];

test bool lambdaPushLoop() {
  Pda m = pdaOf("pda L
                '  start A
                '  final B
                '  A -λ, push(x)-\> A
                '  A -a, ignore-\> B
                '  B -λ, pop(x)-\> B
                '", "L");
  return search(m, "a").accepted && !search(m, "").accepted && !search(m, "aa").accepted;
}

test bool pushOnFollowsTheCourse() {
  Pda m = pdaOf("pda P
                '  start A
                '  final C
                '  A -a, push($)-\> A
                '  A -b, pushOn(1, $)-\> B
                '  B -c, pop(1)-\> C
                '  C -d, pop($)-\> C
                '", "P");
  return search(m, "abcd").accepted && !search(m, "abc").accepted;
}

test bool pdaTrace() {
  Pda m = pdaOf("pda AnBn
                '  start A
                '  final B
                '  A -a, push(a)-\> A
                '  A -λ, ignore-\> B
                '  B -b, pop(a)-\> B
                '", "AnBn");
  if (list[map[str, value]] s := runOf(m, "ab")["steps"]) {
    return [ x["stack"] | x <- s ] == [[], ["a"], ["a"], []]
        && [ x["head"] | x <- s ] == [0, 1, 1, 2]
        && s[1]["notes"] == ["A -a, push(a)-\> A; the stack is now a"]
        && s[3]["notes"] == ["B -b, pop(a)-\> B; the stack is now empty", "B is final, the word is read and the stack is empty, so the word is accepted"];
  }
  return false;
}

map[str, Tm] tmsOf(str text) = tms(load(text, |memory:///t.auto|));

test bool turingTrace() {
  map[str, Tm] ms = tmsOf("tm W
                          '  start 0
                          '  0: RW[x]
                          '");
  Run r = simulate(ms, "W", "ab");
  return tapeText(r) == "#xb" && r.head == 1
      && [ s.note | s <- r.snaps ] == ["start in 0 with the head on cell 0", "0: R", "0: W[x]", "reads x; no transition of 0 applies, so W stops"]
      && [ s.tape | s <- r.snaps ][2] == ["#", "x", "b", "#"];
}

test bool turingFallsOffTheLeft() = verdict(simulate(tmsOf("tm L\n  start 0\n  0: L\n"), "L", "a")) == "error: the head fell off the left end of the tape";

test bool turingTwoEdges() {
  map[str, Tm] ms = tmsOf("tm T
                          '  start 0
                          '  0: R
                          '  1: W[p]
                          '  2: W[q]
                          '  0 -a-\> 1
                          '  0 -!b-\> 2
                          '");
  return verdict(simulate(ms, "T", "a")) == "error: two transitions of 0 apply reading a: a and !b";
}

test bool turingVariableWithoutValue() = verdict(simulate(tmsOf("tm V\n  start 0\n  0: W[$s]\n"), "V", "a")) == "error: $s has no value yet";

test bool turingCall() {
  map[str, Tm] ms = tmsOf("tm RA
                          '  start 0
                          '  0: R[a]
                          'tm Caller
                          '  start 0
                          '  0: C[RA]W[z]
                          '");
  Run r = simulate(ms, "Caller", "ba");
  return tapeText(r) == "#bz" && r.head == 2;
}

Grammar grammarOf(str text, str name) = grammars(load(text, |memory:///g.auto|))[name];

str sameAB = "grammar SameAB
             '  S -\> a B | b A | λ
             '  A -\> a S | b A A
             '  B -\> b S | a B B
             '";

bool derives(Grammar g, str w) = derive(g, tokens(g, w)).found;

test bool sameABIsEqualCounts() {
  Grammar g = grammarOf(sameAB, "SameAB");
  for (n <- [0..7], w <- wordsOfLength(n)) {
    bool equal = size([ c | c <- chars(w), c == "a" ]) == size([ c | c <- chars(w), c == "b" ]);
    if (derives(g, w) != equal) {
      return false;
    }
  }
  return true;
}

list[str] wordsOfLength(0) = [""];
default list[str] wordsOfLength(int n) = [ w + c | w <- wordsOfLength(n - 1), c <- ["a", "b"] ];

test bool leftRecursiveGrammar() {
  Grammar g = grammarOf("grammar Expr
                        '  E -\> E + T | T
                        '  T -\> T * F | F
                        '  F -\> ( E ) | n
                        '", "Expr");
  return derives(g, "n + n * n") && derives(g, "(n+n)*n") && !derives(g, "n +") && !derives(g, "()");
}

test bool multiCharacterTerminals() {
  Grammar g = grammarOf("grammar If
                        '  S -\> if c then S | x
                        '", "If");
  return tokens(g, "if c then x") == ["if", "c", "then", "x"] && derives(g, "if c then if c then x") && !derives(g, "if c then");
}

test bool derivationTreeGrows() {
  Grammar g = grammarOf("grammar AnBn\n  S -\> a S b | a b\n", "AnBn");
  map[str, value] r = runOf(g, "aabb");
  if (list[map[str, value]] s := r["steps"], map[str, value] tree := r["graph"], list[value] nodes := tree["nodes"]) {
    return size(s) == 3 && size(nodes) == 6 && s[0]["shown"] == ["n0"] && s[1]["tape"] == ["a", "S", "b"]
        && s[2]["tape"] == ["a", "a", "b", "b"] && r["verdict"] == "derived in 2 steps";
  }
  return false;
}

test bool gluedSymbolsWarning() {
  set[Message] msgs = check(load("grammar G\n  S -\> aSb | λ\n", |memory:///g.auto|));
  return { m.msg | m <- msgs } == {"aSb is read as one terminal; if you meant a S b, separate the symbols with spaces"};
}

test bool grammarNotInOperations() = "minimize works on finite automata, and G is a grammar" in errors("grammar G\n  S -\> a\nM = minimize(G)\n");

test bool lambdaRulesThatGrowFirst() {
  Grammar g = grammarOf("grammar Nul\n  S -\> A A A A A A b\n  A -\> λ | a\n", "Nul");
  return derives(g, "b") && derives(g, "aab") && !derives(g, "") && !derives(g, "ba");
}

test bool nullableRecursion() {
  Grammar g = grammarOf("grammar Many\n  S -\> S S | A | λ\n  A -\> a | λ\n", "Many");
  return derives(g, "") && derives(g, "aaaa") && !derives(g, "b");
}

test bool earleyAgreesWithSearch() {
  Grammar g = grammarOf(sameAB, "SameAB");
  return all(n <- [0..6], w <- wordsOfLength(n), recognizes(g, tokens(g, w)) == derives(g, w));
}

test bool deepStackIsAccepted() {
  Pda m = pdaOf("pda D
                '  start A
                '  final B
                '  A -λ, push(x)-\> A
                '  A -λ, pushOn(y, x)-\> A
                '  A -λ, pushOn(z, y)-\> A
                '  A -λ, pushOn(u, z)-\> A
                '  A -λ, skip(u)-\> B
                '  B -λ, pop(u)-\> B
                '  B -λ, pop(z)-\> B
                '  B -λ, pop(y)-\> B
                '  B -λ, pop(x)-\> B
                '", "D");
  <yes, path, cut> = search(m, "");
  return accepts(m, "") && yes && !cut && size(path) == 10 && !accepts(m, "a");
}

test bool quickRunsStopEarly() {
  start[Program] p = load("tm Spin\n  start 0\n  0: W[a]\n  0 -\> 0\nrun Spin \"a\"\n", |memory:///q.auto|);
  Expr e = parse(#Expr, "Spin");
  return outcomeOf(modelOf(p), e, "a", quick = true) == "error: the machine ran for more than <quickSteps> steps here; Show runs it for up to <maxSteps>";
}

test bool longTuringRunShowsItsFinalTape() {
  map[str, Tm] ms = tmsOf("tm Spin\n  start 0\n  0: W[a]\n  0 -\> 0\n");
  Run r = simulate(ms, "Spin", "", limit = 3100);
  return size(r.snaps) == keep + 1 && r.snaps[size(r.snaps) - 1].tape == cells(r)
      && r.snaps[size(r.snaps) - 1].head == r.head;
}

test bool syntaxErrorsPointAtTheProblem() {
  str text = "dfa Lists\n  start q0\n  q0 -[-\> q1\n";
  try {
    load(text, |memory:///s.auto|);
  } catch ParseError(loc l): {
    return syntaxError(text, l) == "/s.auto:3:7: error: [ is not expected here; a transition looks like p -a-\> q or p -0,1-\> q, and its labels use only letters and digits\n    q0 -[-\> q1\n        ^";
  }
  return false;
}

Prog simpOf(str text, str name) = simps(load(text, |memory:///m.auto|))[name];

Trace traceOf(str text, str name) {
  Prog g = simpOf(text, name);
  return evaluate(g, g.memory);
}

str swap = "simp Swap\n  memory z = 0, x = 1, y = 2\n  z := !x; (x := !y; y := !z)\n";

str factorial = "simp F\n  memory l = 4, fac = 1\n  while !l \> 0 do (fac := !fac * !l; l := !l - 1)\n";

test bool swapFollowsTheTutoring() {
  Trace t = traceOf(swap, "Swap");
  list[int] stores = [ i | i <- index(t.shots), t.shots[i].changed != "" ];
  return size(t.shots) == 12 && stores == [4, 8, 11] && t.error == ""
      && confText(t.shots[3].conf) == "⟨:= · x := !y; y := !z · nil, 1 · z · nil, {x ↦ 1, y ↦ 2, z ↦ 0}⟩"
      && t.last.m == ("x": 2, "y": 1, "z": 1);
}

test bool factorialFollowsTheSlides() {
  Trace t = traceOf(factorial, "F");
  return t.steps == 82 && t.error == "" && t.last.m == ("fac": 24, "l": 0)
      && confText(t.shots[1].conf) == "⟨!l \> 0 · while · nil, !l \> 0 · fac := !fac * !l; l := !l - 1 · nil, {fac ↦ 1, l ↦ 4}⟩"
      && confText(t.shots[5].conf) == "⟨while · nil, True · !l \> 0 · fac := !fac * !l; l := !l - 1 · nil, {fac ↦ 1, l ↦ 4}⟩"
      && confText(t.shots[19].conf) == "⟨while !l \> 0 do (fac := !fac * !l; l := !l - 1) · nil, nil, {fac ↦ 4, l ↦ 3}⟩"
      && t.shots[82].rule == "⟨while · c, False · B · C · r, m⟩ → ⟨c, r, m⟩";
}

test bool leftOperandIsDeeper() = traceOf("simp P\n  memory a = 10\n  a := !a - 3 * 2\n", "P").last.m == ("a": 4);

test bool sequenceAfterLoop() = traceOf("simp P\n  memory x = 3, y = 0\n  while !x \> 0 do x := !x - 1; y := !y + 1\n", "P").last.m == ("x": 0, "y": 1);

test bool conditionalsAndBooleans() {
  str text = "simp P\n  memory a = 3, b = 7\n  if !a \> !b ∧ ¬(!a = 0) then m := !a else m := !b\n";
  return traceOf(text, "P").last.m["m"] == 7 && traceOf(text, "P").error == "";
}

test bool runtimeErrors() {
  Trace d = traceOf("simp P\n  memory a = 1\n  a := !a / 0\n", "P");
  Trace u = traceOf("simp P\n  a := !b\n", "P");
  return d.error == "1 / 0 divides by zero" && u.error == "b has no value in the memory {}";
}

test bool loopsStop() = evaluate(simpOf("simp P\n  memory a = 1\n  while true do a := !a\n", "P"), ("a": 1), limit = 500).error
                      == "the machine ran for more than 500 steps";

test bool simpRunsNeedAMemory() {
  str text = "simp P\n  x := 1\ndfa D\n  start a\n  final a\n  a -0-\> a\nrun P \"ab\"\nrun D\nrun P {x = 2}\n";
  return errors(text) == {"P is a SIMP program; run it with a memory instead of words, as in: run P {l = 4}",
                          "run without words is for SIMP programs, and D is a finite automaton; give it words, as in: run D \"ab\""};
}

test bool runMemoryReplacesTheProgramMemory() {
  start[Program] p = load(factorial + "run F {l = 5}\n", |memory:///m.auto|);
  return [ execOutcome(modelOf(p), d) | /Decl d := p, d is exec ] == ["⟨nil, nil, {fac ↦ 120, l ↦ 0}⟩ after 101 steps"];
}

test bool viewerShowsBothStacksAndTheMemory() {
  map[str, value] r = runOf(simpOf(factorial, "F"), "");
  if (list[map[str, value]] s := r["steps"], list[value] legend := r["legend"],
      list[map[str, value]] stacks := s[8]["stacks"], list[map[str, value]] c := stacks[0]["items"], list[map[str, value]] res := stacks[1]["items"],
      list[map[str, value]] mem := s[13]["memory"]) {
    return size(s) == 83 && [ x["text"] | x <- c ] == ["!fac * !l", ":=", "l := !l - 1", "while !l \> 0 do (fac := !fac * !l; l := !l - 1)"]
        && [ x["text"] | x <- res ] == ["fac"] && c[3]["short"] == "P"
        && mem == [("var": "fac", "value": "4", "changed": true), ("var": "l", "value": "4", "changed": false)]
        && s[13]["mark"] == true && legend != [];
  }
  return false;
}

test bool viewerReadsTheMemoryInput() {
  Prog g = simpOf(factorial, "F");
  return runOf(g, "l = 3, fac = 1")["verdict"] == "{fac ↦ 6, l ↦ 0}"
      && runOf(g, "l = 3")["verdict"] == "{fac ↦ 6, l ↦ 0}"
      && runOf(g, "l = three")["error"] == "write the memory as l = 4, fac = 1; l = three does not have that form";
}

test bool longSimpRunShowsItsFinalConfiguration() {
  Prog g = simpOf("simp Count\n  memory x = 400\n  while !x \> 0 do x := !x - 1\n", "Count");
  Trace t = evaluate(g, g.memory);
  map[str, value] r = runOf(g, "");
  if (list[map[str, value]] steps := r["steps"]) {
    return t.error == "" && t.steps > keepShots && t.shots[size(t.shots) - 1].conf == t.last
        && steps[size(steps) - 1]["configuration"] == confText(t.last)
        && steps[size(steps) - 1]["index"] == t.steps && r["total"] == t.steps;
  }
  return false;
}

test bool simpTreeHasTheSlideShape() {
  map[str, value] g = graph("S", simpOf(swap, "Swap"), "");
  if (list[map[str, value]] nodes := g["nodes"]) {
    return [ n["label"] | n <- nodes ] == [";", ":=", "z", "!x", ";", ":=", "x", "!y", ":=", "y", "!z"];
  }
  return false;
}
