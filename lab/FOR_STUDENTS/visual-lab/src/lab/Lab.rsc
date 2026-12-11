module lab::Lab

import Content;
import Exception;
import IO;
import lang::json::IO;
import List;
import Map;
import ParseTree;
import Set;
import String;

@synopsis{⟨c, r, m⟩: control, resultado y memoria.}
alias Conf = tuple[list[value] control, list[value] resultado, map[str, value] memoria];

public int maxPasos = 2000;

@synopsis{Dibuja los árboles de `g` para el texto.}
Content explorar(type[&T <: Tree] g, str ejemplo)
  = ventana("mi gramática", ejemplo, map[str, value] (str w) { return mirar(g, w); });

@synopsis{Anima `paso` sobre el texto.}
Content animar(type[&T <: Tree] g, &P paso, str ejemplo)
  = ventana("mi máquina", ejemplo, map[str, value] (str w) { return correr(g, paso, w); });

@synopsis{Número de árboles de `g` para el texto; 0 si no se puede leer.}
int lecturas(type[&T <: Tree] g, str texto) {
  try {
    return size(lecturasDe(parse(g, trim(texto), |memory:///entrada|, allowAmbiguity = true)));
  } catch ParseError(_): {
    return 0;
  }
}

@synopsis{Última configuración; lanza un texto si la máquina no termina bien.}
Conf ejecutar(type[&T <: Tree] g, &P paso, str texto) {
  <r, k> = maquina(g, paso, texto);
  if (str e := r["error"] ? "", e != "") {
    throw e;
  }
  if (bool ok := r["accepted"], !ok, list[map[str, value]] ps := r["steps"], list[str] notas := ps[size(ps) - 1]["notes"]) {
    throw "<r["verdict"]>: <intercalate(" ", notas)>";
  }
  return k;
}

@synopsis{Guarda la traza en JSON.}
void guardar(type[&T <: Tree] g, &P paso, str texto, loc archivo) {
  writeJSON(archivo, correr(g, paso, texto), indent = 2);
}

alias Dibujo = tuple[list[map[str, value]] nodos, list[map[str, value]] aristas];

map[str, value] nodo(str id, str rotulo, bool hoja) = ("id": id, "label": rotulo, "terminal": hoja, "initial": false, "final": false, "note": "");

map[str, value] arista(str p, str q) = ("id": "<p>→<q>", "source": p, "target": q, "label": "");

bool esLayout(Tree t) = appl(prod(layouts(_), _, _), _) := t;
bool esLiteral(Tree t) = appl(prod(lit(_), _, _), _) := t || appl(prod(cilit(_), _, _), _) := t;
bool esLexico(Tree t) = appl(prod(lex(_), _, _), _) := t || appl(prod(label(_, lex(_)), _, _), _) := t;

@synopsis{Salta las reglas de cadena, como Exp = Num.}
Tree pelar(Tree t) {
  if (appl(_, list[Tree] args) := t, !esLexico(t), [Tree x] := [ a | a <- args, !esLayout(a) ], !esLiteral(x)) {
    return pelar(x);
  }
  return t;
}

list[Tree] hijos(Tree t) {
  if (esLexico(t) || !(appl(_, _) := t)) {
    return [];
  }
  list[Tree] out = [];
  for (a <- t.args, !esLayout(a), !esLiteral(a)) {
    if (appl(regular(_), list[Tree] xs) := a) {
      out += [ x | x <- xs, !esLayout(x), !esLiteral(x) ];
    } else {
      out += [a];
    }
  }
  return out;
}

str rotulo(Tree t) {
  if (appl(regular(_), _) := t) {
    return "secuencia";
  }
  if (esLexico(t) || hijos(t) == []) {
    return trim("<t>");
  }
  list[str] lits = [ "<a>" | a <- t.args, esLiteral(a) ];
  return lits == [] ? "·" : intercalate(" ", lits);
}

str donde(Tree t) = "<t.src.offset>_<t.src.length>";

Dibujo dibujo(Tree t0, str pre) {
  Tree t = pelar(t0);
  list[Tree] ks = hijos(t);
  list[map[str, value]] ns = [nodo(pre + donde(t), rotulo(t), ks == [])];
  list[map[str, value]] es = [];
  for (k <- ks) {
    Dibujo d = dibujo(k, pre);
    es += [arista(pre + donde(t), pre + donde(pelar(k)))] + d.aristas;
    ns += d.nodos;
  }
  return <ns, es>;
}

list[Tree] lecturasDe(amb(set[Tree] alts)) = [ *lecturasDe(a) | a <- toList(alts) ][..8];
list[Tree] lecturasDe(t:appl(Production p, list[Tree] args)) {
  list[list[Tree]] partes = [[]];
  for (a <- args) {
    partes = [ ps + [x] | ps <- partes, x <- lecturasDe(a) ][..8];
  }
  return [ (t.src?) ? appl(p, ps, src = t.src) : appl(p, ps) | ps <- partes ];
}
default list[Tree] lecturasDe(Tree t) = [t];

str conParentesis(Tree t0) {
  Tree t = pelar(t0);
  if (hijos(t) == []) {
    return trim("<t>");
  }
  return "(" + intercalate(" ", [ esLiteral(a) ? "<a>" : conParentesis(a) | a <- t.args, !esLayout(a) ]) + ")";
}

map[str, value] noEntiendo(str w, loc l)
  = ("error": l.offset >= size(w) ? "el texto termina antes de tiempo: tu gramática espera algo más después de «<w>»"
                                  : "tu gramática no espera «<w[l.offset]>» en la posición <l.offset + 1> de «<w>»");

map[str, value] paso0(list[str] activos, list[str] notas) = ("states": activos, "moves": [], "jumps": [], "notes": notas, "read": false);

map[str, value] mirar(type[&T <: Tree] g, str w0) {
  str w = trim(w0);
  try {
    list[Tree] ts = lecturasDe(parse(g, w, |memory:///entrada|, allowAmbiguity = true));
    list[map[str, value]] ns = [];
    list[map[str, value]] es = [];
    if (size(ts) > 1) {
      ns += [nodo("raiz", "<size(ts)> lecturas", false)];
    }
    list[map[str, value]] pasos = [];
    for (i <- index(ts)) {
      Dibujo d = dibujo(ts[i], "l<i>_");
      ns += d.nodos;
      es += d.aristas + (size(ts) > 1 ? [arista("raiz", "l<i>_" + donde(pelar(ts[i])))] : []);
      pasos += [paso0([ q | n <- d.nodos, str q := n["id"] ],
                      size(ts) == 1 ? ["una sola lectura: <conParentesis(ts[i])>"]
                                    : ["lectura <i + 1> de <size(ts)>: <conParentesis(ts[i])>", "tu gramática es ambigua: decide cuál lectura quieres con prioridades (\>) o asociatividad (left, right)"])];
    }
    return ("verdict": size(ts) == 1 ? "sin ambigüedad" : "AMBIGUA: <size(ts)> lecturas", "accepted": size(ts) == 1, "steps": pasos,
            "graph": ("name": "", "word": w, "nodes": ns, "edges": es, "direction": "TB"));
  } catch ParseError(loc l): {
    return noEntiendo(w, l);
  }
}

str texto(value v) = (Tree t := v) ? trim(visit ("<t>") { case /[\ \t\r\n]+/ => " " }) : ((str s := v) ? s : "<v>");

map[str, value] celda(value x) = ("text": texto(x), "short": "", "node": (Tree t := x) ? donde(pelar(t)) : "");

map[str, value] pila(str nombre, list[value] xs) = ("name": nombre, "empty": "nil", "items": [ celda(x) | x <- xs ]);

map[str, value] foto(Conf k, Conf antes, list[str] notas) {
  map[str, value] m = paso0([ donde(pelar(t)) | k.control != [], Tree t := k.control[0] ], notas);
  m += ("stacks": [pila("control c", k.control), pila("resultado r", k.resultado)],
        "mark": k.memoria != antes.memoria,
        "configuration": "⟨<intercalate(" · ", [ texto(x) | x <- k.control ] + ["nil"])>,  <intercalate(" · ", [ texto(x) | x <- k.resultado ] + ["nil"])>,  {<intercalate(", ", [ "<x> ↦ <texto(k.memoria[x])>" | x <- sort(domain(k.memoria)) ])>}⟩");
  if (k.memoria != ()) {
    m += ("memory": [ ("var": x, "value": texto(k.memoria[x]), "changed": x notin antes.memoria || antes.memoria[x] != k.memoria[x])
                    | x <- sort(domain(k.memoria)) ]);
  }
  return m;
}

Conf comoConf(Conf k) = k;

str falta(Conf k)
  = "tu función paso no tiene un caso para esta configuración: control = [<intercalate(", ", [ "«<texto(x)>»" | x <- k.control ])>], resultado = [<intercalate(", ", [ texto(x) | x <- k.resultado ])>]";

map[str, value] correr(type[&T <: Tree] g, &P paso, str w) = maquina(g, paso, w)[0];

tuple[map[str, value], Conf] maquina(type[&T <: Tree] g, &P paso, str w0) {
  str w = trim(w0);
  Conf k = <[], [], ()>;
  try {
    Tree t = parse(g, w, |memory:///entrada|);
    Dibujo d = dibujo(t, "");
    k = <[t], [], ()>;
    list[map[str, value]] pasos = [foto(k, k, ["inicio: el programa está solo en la pila de control; el resultado y la memoria están vacíos"])];
    str fin = "";
    while (k.control != [] && fin == "") {
      if (size(pasos) > maxPasos) {
        fin = "la máquina dio más de <maxPasos> pasos: ¿alguna regla no avanza?";
        pasos += [foto(k, k, [fin])];
        break;
      }
      try {
        Conf sig = comoConf(paso(k));
        pasos += [foto(sig, k, [])];
        k = sig;
      } catch CallFailed(_): {
        fin = "falta una regla";
        pasos += [foto(k, k, [falta(k)])];
      } catch NoSuchKey(value x): {
        fin = "falta un valor en la memoria";
        pasos += [foto(k, k, ["«<texto(x)>» no tiene valor en la memoria: ¿se declaró antes de usarlo?"])];
      }
    }
    str res = "[<intercalate(", ", [ texto(x) | x <- k.resultado ])>]";
    if (fin == "" && list[str] ns := pasos[size(pasos) - 1]["notes"]) {
      pasos[size(pasos) - 1]["notes"] = ns + ["fin: la pila de control está vacía; el resultado es <res>"];
    }
    return <("verdict": fin == "" ? "resultado <res>" : fin, "accepted": fin == "", "steps": pasos,
            "graph": ("name": "", "word": w, "nodes": d.nodos, "edges": d.aristas, "direction": "TB")), k>;
  } catch ParseError(loc l): {
    return <noEntiendo(w, l), k>;
  } catch Ambiguity(_, _, _): {
    return <("error": "tu gramática es ambigua con «<w>»: míralo con explorar y corrígela antes de animar"), k>;
  }
}

Response (Request) servidor(map[str, value] forma, map[str, value] (str) correrCon) {
  Response responder(get(/^\/automaton/)) = jsonResponse(ok(), (), forma);
  Response responder(get(/^\/run/, parameters = ps)) = jsonResponse(ok(), (), correrCon(ps["word"] ? ""));
  Response responder(get(/^\/lib\/<file:[a-z\-]+\.js>$/)) = response(getResource("visual-lab-<file>"));
  default Response responder(get(_)) = response(getResource("visual-lab-visor.html"));
  return responder;
}

Content ventana(str nombre, str ejemplo, map[str, value] (str) correrCon)
  = content("visual-lab-<nombre>", servidor(("name": nombre, "word": ejemplo, "nodes": [], "edges": [], "direction": "TB"), correrCon),
            title = nombre, viewColumn = -2);
