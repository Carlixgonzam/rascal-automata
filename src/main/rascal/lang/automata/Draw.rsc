module lang::automata::Draw

import Content;
import IO;
import List;
import String;
import util::Math;
import vis::Graphs;

data CytoElement(int size = 1, str role = "state", str initial = "no", str final = "no", str wide = "no");

data CytoStyle(str height = "label", str \border-width = "1.5", str \border-style = "solid",
               str \loop-direction = "0deg", str \loop-sweep = "-50deg");

data CytoLayout(str rankDir = "LR");

alias Drawing = list[CytoData];

str flag(bool b) = b ? "yes" : "no";

@synopsis{A circle wide enough for its label; labels that would need a very big circle get a rounded box.}
CytoData state(str id, str label, bool initial, bool final) {
  int widest = max([ size(line) | line <- split("\n", label) ]);
  return cytodata(\node(id, label = label, size = max(44, 7 * widest + 18), role = "state",
                        initial = flag(initial), final = flag(final), wide = flag(widest > 10)));
}

Drawing entry(str q) = [cytodata(\node("\>" + q, label = "", role = "entry")),
                        cytodata(\edge("\>" + q, q, id = "\>\>" + q, label = "", role = "entry"))];

CytoData arrow(str id, str from, str to, str label) = cytodata(\edge(from, to, id = id, label = label, role = "arrow"));

CytoData leaf(str id, str label, bool terminal) = cytodata(\node(id, label = label, role = terminal ? "terminal" : "tree"));

CytoData branch(str id, str from, str to) = cytodata(\edge(from, to, id = id, label = "", role = "branch"));

CytoStyleOf only(CytoSelector which, CytoStyle style) = cytoStyleOf(selector = which, style = style);

list[CytoStyleOf] shapes = [
  only(\node(equal("final", "yes")), cytoNodeStyle(\border-style = "double", \border-width = "5")),
  only(\node(equal("wide", "yes")), cytoNodeStyle(shape = CytoNodeShape::\round-rectangle(), width = "label", height = "label")),
  only(\node(equal("role", "entry")), cytoNodeStyle(width = "1", height = "1", \border-width = "0", opacity = "0")),
  only(or([\node(equal("role", "tree")), \node(equal("role", "terminal"))]), cytoNodeStyle(shape = CytoNodeShape::\round-rectangle(), width = "label", height = "label",
                                               padding = "5", \border-width = "0")),
  only(\edge(equal("role", "branch")), cytoEdgeStyle(width = 1, \curve-style = CytoCurveStyle::straight(),
                                                 \target-arrow-shape = CytoArrowHeadStyle::none()))
];

@synopsis{The vis::Graphs server of a drawing, which answers /cytoscape with its nodes, edges, styles and layout.}
Response (Request) graphOf(Drawing d) = graphServer(cytoscape(d, cfg = cytoGraphConfig(
  nodeStyle = cytoNodeStyle(shape = CytoNodeShape::ellipse(), width = "data(size)", height = "data(size)", padding = "0", label = "data(label)",
                            \font-size = "15", \text-wrap = CytoTextWrap::wrap(),
                            \text-valign = CytoVerticalAlign::center(), \text-halign = CytoHorizontalAlign::center(), \border-width = "1.5"),
  edgeStyle = cytoEdgeStyle(width = 1, label = "data(label)", \target-arrow-shape = CytoArrowHeadStyle::triangle(),
                            \curve-style = CytoCurveStyle::bezier(), \loop-direction = "0deg", \loop-sweep = "-50deg"),
  styles = shapes,
  \layout = defaultDagreLayout()[rankDir = "LR"])));

Content window(str name, Drawing d, str word, str hint, map[str, value] (str) runner) {
  Response (Request) graph = graphOf(d);
  Response reply(get(/^\/input/)) = response(("name": name, "word": word, "hint": hint));
  Response reply(get(/^\/run/, parameters = ps)) = response(runner(ps["word"] ? ""));
  Response reply(get(/^\/<file:[a-z\-]+\.(js|css)>$/)) = response(getResource("automata-<file>"));
  Response reply(r: get(/^\/cytoscape$/)) = graph(r);
  default Response reply(get(_)) = response(getResource("automata-viewer.html"));
  return content("automaton-<name>", reply, title = name, viewColumn = -2);
}
