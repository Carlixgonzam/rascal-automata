module lab::Visor

import Content;
import IO;
import vis::Graphs;

data CytoElement(str role = "tree");

data CytoStyle(str height = "label", str \border-width = "0");

alias Dibujo = list[value];

value nodo(str id, str rotulo, bool hoja) = cytodata(\node(id, label = rotulo, role = hoja ? "terminal" : "tree"));

value arista(str p, str q) = cytodata(\edge(p, q, id = "<p>→<q>", label = "", role = "branch"));

list[str] nodos(Dibujo d) = [ id | cytodata(\node(str id)) <- d ];

Response (Request) grafoVacio() = graphServer(cytoscape([], cfg = cytoGraphConfig(
  nodeStyle = cytoNodeStyle(shape = CytoNodeShape::\round-rectangle(), width = "label", height = "label", padding = "5", label = "data(label)",
                            \font-size = "15", \text-valign = CytoVerticalAlign::center(), \text-halign = CytoHorizontalAlign::center(), \border-width = "0"),
  edgeStyle = cytoEdgeStyle(width = 1, label = "data(label)", \curve-style = CytoCurveStyle::straight(), \target-arrow-shape = CytoArrowHeadStyle::none()),
  \layout = defaultDagreLayout())));

@synopsis{Abre el visor; `correr` responde con los pasos de cada texto.}
Content ventana(str nombre, str ejemplo, map[str, value] (str) correr) {
  Response (Request) vacio = grafoVacio();
  Response responder(get(/^\/input/)) = response(("name": nombre, "word": ejemplo, "hint": "texto"));
  Response responder(get(/^\/run/, parameters = ps)) = response(correr(ps["word"] ? ""));
  Response responder(get(/^\/<file:[a-z\-]+\.(js|css)>$/)) = response(getResource("visual-lab-<file>"));
  Response responder(r: get(/^\/cytoscape$/)) = vacio(r);
  default Response responder(get(_)) = response(getResource("visual-lab-visor.html"));
  return content("visual-lab-<nombre>", responder, title = nombre, viewColumn = -2);
}
