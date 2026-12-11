module lang::automata::Main

import Exception;
import IO;
import lang::automata::Build;
import lang::automata::Check;
import lang::automata::Report;
import lang::automata::Syntax;
import List;
import String;
import util::Math;
import Message;
import ParseTree;

str pos(loc l) = "<l.scheme == "cwd" ? l.path[1..] : l.path>:<l.begin.line>:<l.begin.column + 1>";

str level(error(_, _)) = "error";
str level(warning(_, _)) = "warning";
default str level(Message _) = "info";

bool runAll(start[Program] p) {
  set[Message] msgs = check(p);
  for (<_, m> <- sort([ <m.at.offset, m> | m <- msgs ])) {
    println("<pos(m.at)>: <level(m)>: <m.msg>");
  }
  if (hasErrors(msgs)) {
    return false;
  }
  Model model = modelOf(p);
  Env defs = model.defs;
  bool ok = true;
  for (Decl d <- p.top.decls) {
    if (d is run) {
      for (w <- d.words) {
        println("run <d.subject> <w>: <outcomeOf(model, d.subject, wordOf(w))>");
      }
    } else if (d is exec) {
      str given = "<d.memory>";
      println("run <d.name><given == "" ? "" : " " + given>: <execOutcome(model, d)>");
    } else if (d is check) {
      println("check <d.subject> = <d.expected>: <compare("<d.subject>", "<d.expected>", eval(d.subject, defs), eval(d.expected, defs))>");
      ok = ok && same(eval(d.subject, defs), eval(d.expected, defs));
    } else if (d is show) {
      list[str] rows = showOf(model, d.subject);
      println("show <d.subject>: <rows[0]>");
      for (row <- rows[1..]) {
        println("  <row>");
      }
    }
  }
  return ok;
}

bool runFile(loc file) {
  try {
    return runAll(load(file));
  } catch ParseError(loc l): {
    println(syntaxError(readFile(file), l));
    return false;
  }
}

str syntaxError(str text, loc l) {
  list[str] lines = split("\n", text);
  int row = l.begin.line;
  str line = row - 1 < size(lines) ? lines[row - 1] : "";
  int col = l.begin.column;
  str found = l.offset < size(text) ? text[l.offset] : "";
  str what = found == "" ? "the file ends too early" : (found == "\n" ? "this line ends too early" : "<found> is not expected here");
  str msg = "<pos(l)>: error: <what>";
  str hint = syntaxHint(lines, row);
  if (hint != "") {
    msg += "; <hint>";
  }
  return msg + "\n  <line>\n  <( "" | it + (line[i] == "\t" ? "\t" : " ") | i <- [0..min(col, size(line))] )>^";
}

@synopsis{A hint based on the kind of declaration the error is in, found by looking back for the line that starts it.}
str syntaxHint(list[str] lines, int row) {
  for (i <- [row - 1, row - 2..-1], i < size(lines), /^<kind:dfa|nfa|regex|pda|tm|grammar|simp>\b/ := lines[i]) {
    switch (kind) {
      case /dfa|nfa/: return "a transition looks like p -a-\> q or p -0,1-\> q, and its labels use only letters and digits";
      case "regex": return "a regular expression uses letters, digits, | * + ? ( ), λ and ∅";
      case "pda": return "a transition looks like p -a, push(x)-\> q; each operation takes one stack symbol, and characters other than letters, digits and $ # + * / = . ; go between single quotes, as in \'(\'";
      case "tm": return "a node looks like 0: R, and an edge like 0 -a-\> 1, 0 -!a,b-\> 1 or 0 -\> 1";
      case "grammar": return "a rule looks like S -\> a S b | λ, with the symbols separated by spaces";
      case "simp": return "a SIMP program uses x := E, C; C, if B then C else C, or while B do C; read memory with !x";
    }
  }
  return "a declaration starts with dfa, nfa, regex, pda, tm, grammar, simp, run, show, check, or a name followed by =";
}

int main(list[str] args) {
  if (args == []) {
    println("usage: automata FILE.auto ...");
    return 2;
  }
  list[bool] results = [ runFile(arg[0] == "/" ? |file:///| + arg : |cwd:///| + arg) | arg <- args ];
  return false in results ? 1 : 0;
}
