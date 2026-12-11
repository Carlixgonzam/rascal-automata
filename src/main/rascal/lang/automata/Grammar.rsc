module lang::automata::Grammar

import List;
import Set;
import String;

alias Rules = lrel[str lhs, list[str] rhs];

data Grammar = cfg(str axiom, Rules rules);

set[str] nonterminals(Grammar g) = toSet(g.rules.lhs);

alias Form = list[str];

alias Expansion = tuple[Form form, int at, list[str] rhs];

public int maxForms = 100000;

int leftmost(Grammar g, Form f) {
  set[str] ns = nonterminals(g);
  for (i <- index(f), f[i] in ns) {
    return i;
  }
  return -1;
}

list[str] tokens(Grammar g, str word) {
  set[str] terminals = { s | <_, rhs> <- g.rules, s <- rhs } - nonterminals(g);
  if (any(t <- terminals, size(t) > 1)) {
    return [ x | x <- split(" ", word), x != "" ];
  }
  return [ word[i] | i <- [0..size(word)], word[i] != " " ];
}

set[str] nullables(Grammar g) {
  set[str] n = {};
  solve (n) {
    n += { lhs | <lhs, rhs> <- g.rules, !any(s <- rhs, s notin n) };
  }
  return n;
}

@synopsis{The length of the shortest word each nonterminal derives; nonterminals that derive no word are missing.}
map[str, int] shortest(Grammar g) {
  set[str] ns = nonterminals(g);
  map[str, int] m = ();
  solve (m) {
    for (<lhs, rhs> <- g.rules, !any(s <- rhs, s in ns, s notin m)) {
      int n = ( 0 | it + (s in ns ? m[s] : 1) | s <- rhs );
      if (lhs notin m || n < m[lhs]) {
        m[lhs] = n;
      }
    }
  }
  return m;
}

alias Earley = tuple[int rule, int dot, int origin];

@synopsis{Earley recognizer: decides exactly whether the grammar derives w, also with λ rules and left recursion.}
bool recognizes(Grammar g, list[str] w) {
  set[str] ns = nonterminals(g);
  set[str] nullable = nullables(g);
  list[list[str]] rhss = [ rhs | <_, rhs> <- g.rules ];
  list[str] lhss = [ lhs | <lhs, _> <- g.rules ];
  list[set[Earley]] chart = [ {} | _ <- [0..size(w) + 1] ];
  chart[0] = { <r, 0, 0> | r <- index(lhss), lhss[r] == g.axiom };
  for (k <- [0..size(w) + 1]) {
    set[Earley] items = chart[k];
    solve (items) {
      for (<r, d, orig> <- items) {
        if (d < size(rhss[r])) {
          str s = rhss[r][d];
          if (s in ns) {
            items += { <r2, 0, k> | r2 <- index(lhss), lhss[r2] == s };
            if (s in nullable) {
              items += {<r, d + 1, orig>};
            }
          }
        } else {
          set[Earley] before = orig == k ? items : chart[orig];
          items += { <r2, d2 + 1, o2> | <r2, d2, o2> <- before, d2 < size(rhss[r2]), rhss[r2][d2] == lhss[r] };
        }
      }
    }
    chart[k] = items;
    if (k < size(w)) {
      chart[k + 1] = { <r, d + 1, orig> | <r, d, orig> <- items, d < size(rhss[r]), rhss[r][d] notin ns, rhss[r][d] == w[k] };
    }
  }
  return any(<r, d, 0> <- chart[size(w)], lhss[r] == g.axiom, d == size(rhss[r]));
}

@synopsis{Whether the sentential form f can still derive w: the terminals before its leftmost nonterminal match w, and the shortest word it derives is not longer than w.}
bool fits(Grammar g, map[str, int] least, Form f, list[str] w) {
  int i = leftmost(g, f);
  list[str] fixed = i == -1 ? f : f[..i];
  if (size(fixed) > size(w) || fixed != w[..size(fixed)]) {
    return false;
  }
  set[str] ns = nonterminals(g);
  if (any(s <- f, s in ns, s notin least)) {
    return false;
  }
  return ( 0 | it + (s in ns ? least[s] : 1) | s <- f ) <= size(w);
}

tuple[bool found, list[Expansion] steps, bool cut] derive(Grammar g, list[str] w, int limit = maxForms) {
  if (!recognizes(g, w)) {
    return <false, [], false>;
  }
  map[str, int] least = shortest(g);
  Form first = [g.axiom];
  map[Form, Expansion] parent = ();
  list[Form] todo = [first];
  set[Form] seen = {first};
  int k = 0;
  while (k < size(todo)) {
    Form f = todo[k];
    k += 1;
    if (f == w) {
      return <true, trail(parent, f), false>;
    }
    if (size(seen) > limit) {
      return <false, [], true>;
    }
    int i = leftmost(g, f);
    if (i == -1) {
      continue;
    }
    for (<lhs, rhs> <- g.rules, lhs == f[i]) {
      Form next = f[..i] + rhs + f[i + 1..];
      if (next notin seen && fits(g, least, next, w)) {
        seen += {next};
        parent[next] = <f, i, rhs>;
        todo += [next];
      }
    }
  }
  return <false, [], false>;
}

list[Expansion] trail(map[Form, Expansion] parent, Form f) {
  list[Expansion] steps = [];
  while (f in parent) {
    steps = [parent[f]] + steps;
    f = parent[f].form;
  }
  return steps;
}

str sentence(list[str] syms) = syms == [] ? "λ" : intercalate(" ", syms);
