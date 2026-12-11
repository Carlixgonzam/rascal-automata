module lang::automata::Stack

import lang::automata::Core;
import List;
import Set;
import String;

alias Moves = rel[str from, str read, str top, list[str] put, str to, str op];

data Pda = pushdown(set[str] alphabet, set[str] states, str initial, set[str] final, Moves delta);

alias Config = tuple[str state, list[str] stack, int at];

alias Step = tuple[Config config, str move];

public int maxConfigs = 200000;

list[Step] successors(Pda m, list[str] w, Config c)
  = [ <<q, put + (top == "" ? c.stack : c.stack[1..]), c.at + size(r)>, "<c.state> -<op>-\> <q>">
    | <p, r, top, put, q, op> <- m.delta, p == c.state,
      r == "" || (c.at < size(w) && w[c.at] == r),
      top == "" || (c.stack != [] && c.stack[0] == top) ];

bool accepting(Pda m, list[str] w, Config c) = c.at == size(w) && c.state in m.final && c.stack == [];

list[Step] pathTo(map[Config, Step] parent, Config c) {
  list[Step] path = [];
  while (c in parent) {
    path = [<c, parent[c].move>] + path;
    c = parent[c].config;
  }
  return [<c, "">] + path;
}

str bottom = "⊥⊥";

str sink = "@";

str at(str q, int i) = "<q>@<i>";

alias Saturation = rel[str from, str top, str to];

@synopsis{Configurations that can still end in acceptance, as the pre* automaton of the pushdown system (Bouajjani, Esparza and Maler). Its states are pairs of a PDA state and a position in the word; a stack is read top first and ends with the bottom marker.}
Saturation canAccept(Pda m, list[str] w) {
  int n = size(w);
  set[str] gamma = { t | <_, _, t, _, _, _> <- m.delta, t != "" } + { s | <_, _, _, put, _, _> <- m.delta, s <- put } + {bottom};
  list[tuple[str from, str top, str to, list[str] put]] rules = [];
  for (<p, r, top, put, q, _> <- m.delta, i <- [0..n + 1], r == "" || (i < n && w[i] == r)) {
    str from = at(p, i);
    str to = at(q, i + size(r));
    if (top == "") {
      rules += [ <from, g, to, put + [g]> | g <- gamma ];
    } else {
      rules += [<from, top, to, put>];
    }
  }
  Saturation t = { <at(f, n), bottom, sink> | f <- m.final };
  solve (t) {
    for (<from, top, to, put> <- rules) {
      set[str] ends = {to};
      for (s <- put) {
        ends = { e | x <- ends, e <- t[x, s] };
      }
      t += { <from, top, e> | e <- ends };
    }
  }
  return t;
}

bool good(Saturation t, Config c) {
  set[str] now = {at(c.state, c.at)};
  for (s <- c.stack + [bottom]) {
    now = { e | x <- now, e <- t[x, s] };
  }
  return sink in now;
}

bool accepts(Pda m, str word) = m.initial != "" && good(canAccept(m, chars(word)), <m.initial, [], 0>);

@synopsis{The verdict is exact. For an accepted word the path is a shortest accepting computation; for a rejected word it is the computation that read the most, searched with a bounded stack.}
tuple[bool accepted, list[Step] path, bool cut] search(Pda m, str word) {
  list[str] w = chars(word);
  if (m.initial != "") {
    Saturation t = canAccept(m, w);
    Config init = <m.initial, [], 0>;
    if (good(t, init)) {
      return guided(m, w, t, init);
    }
  }
  <path, cut> = explore(m, w);
  return <false, path, cut>;
}

tuple[bool accepted, list[Step] path, bool cut] guided(Pda m, list[str] w, Saturation t, Config init) {
  map[Config, Step] parent = ();
  list[Config] todo = [init];
  set[Config] seen = {init};
  int i = 0;
  while (i < size(todo)) {
    Config c = todo[i];
    i += 1;
    if (accepting(m, w, c)) {
      return <true, pathTo(parent, c), false>;
    }
    if (size(seen) > maxConfigs) {
      return <true, [<init, "">], true>;
    }
    for (<Config d, str move> <- successors(m, w, c), d notin seen, good(t, d)) {
      seen += {d};
      parent[d] = <c, move>;
      todo += [d];
    }
  }
  return <true, [<init, "">], true>;
}

tuple[list[Step] path, bool cut] explore(Pda m, list[str] w) {
  int height = (size(w) + 1) * (size(m.states) + 1);
  Config init = <m.initial, [], 0>;
  map[Config, Step] parent = ();
  list[Config] todo = [init];
  set[Config] seen = {init};
  Config best = init;
  int i = 0;
  while (i < size(todo)) {
    Config c = todo[i];
    i += 1;
    if (c.at > best.at) {
      best = c;
    }
    if (size(seen) > maxConfigs) {
      return <pathTo(parent, best), true>;
    }
    for (<Config d, str move> <- successors(m, w, c), size(d.stack) <= height, d notin seen) {
      seen += {d};
      parent[d] = <c, move>;
      todo += [d];
    }
  }
  return <pathTo(parent, best), false>;
}
