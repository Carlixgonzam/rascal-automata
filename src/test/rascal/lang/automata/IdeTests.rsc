module lang::automata::IdeTests

import IO;
import lang::automata::Ide;
import List;
import ParseTree;
import Set;
import util::LanguageServer;

list[loc] files = [|cwd:///test/files/course.auto|, |cwd:///test/files/errors.auto|, |cwd:///test/files/pda.auto|, |cwd:///test/files/turing.auto|, |cwd:///test/files/grammar.auto|, |cwd:///test/files/simp.auto|];

Tree parseWith(set[LanguageService] services, loc file) {
  for (parsing(Tree (str, loc) f) <- services) {
    return f(readFile(file), file);
  }
  throw "no parser";
}

test bool everyServiceRuns() {
  set[LanguageService] services = contributions();
  for (loc file <- files) {
    Tree t = parseWith(services, file);
    for (analysis(Summary (loc, Tree) f) <- services) {
      f(file, t);
    }
    for (documentSymbol(list[DocumentSymbol] (Tree) f) <- services) {
      f(t);
    }
    for (codeLens(lrel[loc, Command] (Tree) f) <- services) {
      f(t);
    }
    for (inlayHint(list[InlayHint] (Tree) f) <- services) {
      f(t);
    }
  }
  return true;
}

test bool courseGivesButtonsAndHints() {
  set[LanguageService] services = contributions();
  Tree t = parseWith(services, files[0]);
  int buttons = ( 0 | it + size(f(t)) | codeLens(lrel[loc, Command] (Tree) f) <- services );
  int hints = ( 0 | it + size(f(t)) | inlayHint(list[InlayHint] (Tree) f) <- services );
  return buttons == 12 && hints == 14;
}

test bool errorsAreReported() {
  set[LanguageService] services = contributions();
  Tree t = parseWith(services, files[1]);
  int messages = ( 0 | it + size(f(files[1], t).messages) | analysis(Summary (loc, Tree) f) <- services );
  return messages == 10;
}

test bool simpResultsStayOnTheirLine() {
  set[LanguageService] services = contributions();
  str text = "simp S\n  memory n = 1\n  n := 2\n\nrun S\n\nrun S {n = 3}\n\nrun S\n";
  Tree t = [ f(text, |memory:///s.auto|) | parsing(Tree (str, loc) f) <- services ][0];
  return [ h.position.end.line | inlayHint(list[InlayHint] (Tree) f) <- services, h <- f(t) ] == [5, 7, 9];
}

test bool examplesHaveMistakesOnlyInTheLastOne() {
  set[LanguageService] services = contributions();
  lrel[str, int] messages = [];
  for (loc file <- sort(|cwd:///examples/|.ls)) {
    Tree t = parseWith(services, file);
    messages += [<file.file, ( 0 | it + size(f(file, t).messages) | analysis(Summary (loc, Tree) f) <- services )>];
  }
  return size(messages) == 9 && [ m | m:<_, n> <- messages, n > 0 ] == [<"9-mistakes.auto", 5>];
}

test bool resultsSurviveAnErrorElsewhere() {
  set[LanguageService] services = contributions();
  str text = "dfa P\n  start a\n  final a\n  a -0-\> a\nrun P \"00\"\nrun P \"02\"\nM = minimize(P)\n";
  Tree t = [ f(text, |memory:///s.auto|) | parsing(Tree (str, loc) f) <- services ][0];
  int hints = ( 0 | it + size(f(t)) | inlayHint(list[InlayHint] (Tree) f) <- services );
  int buttons = ( 0 | it + size(f(t)) | codeLens(lrel[loc, Command] (Tree) f) <- services );
  return hints == 2 && buttons == 3;
}
