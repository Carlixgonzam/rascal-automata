# Laboratorio visual de Rascal y Proyecto 4

Material para ISIS-2111 PLE. Los estudiantes escriben una gramática y una
máquina abstracta en Rascal, y un visor les muestra lo que hace su código: los
árboles de su gramática (todas las lecturas, si es ambigua) y la ejecución paso a
paso, con la pila de control, la pila de resultados y la memoria. El visor es el
de `rascal-automata`, con los textos en español. `visual-lab-visor.css` y
`visual-lab-visor.js` son copias exactas de `automata-viewer.css` y
`automata-viewer.js`; `test.sh` avisa si dejan de ser iguales.

```
lab/
├── enunciado/            borrador del Proyecto 4 (proyecto4.tex y su PDF)
├── FOR_STUDENTS/
│   └── visual-lab/       proyecto Rascal que se entrega a los estudiantes
│       ├── README.md     guía: retos 0 a 4 y errores comunes
│       └── src/
│           ├── lab/Lab.rsc            explorar, animar, lecturas, ejecutar, guardar
│           ├── lab/Visor.rsc          abre el visor con vis::Graphs
│           ├── visual-lab-*           página, estilos y código del visor
│           └── retos/                 MiLenguaje.rsc (esqueleto) y Pruebas.rsc
└── FOR_TA/               solución y guía para monitores (no está en git)
```

`FOR_STUDENTS/visual-lab` se basta solo: no depende del resto del repositorio ni
de Maven. Se abre en VS Code con la extensión oficial de Rascal.

`FOR_TA` está en `.gitignore` porque este repositorio es público: ahí van la
solución de los retos y la guía con la rúbrica sugerida.

## Verificación

Probado el 16 de diciembre de 2026 con Rascal 0.42.2 y con el `rascal.jar` de la
extensión de VS Code `usethesource.rascalmpl` 0.14.2:

- el esqueleto pasa 3 de 16 pruebas, y las demás fallan con un mensaje que dice
  qué falta;
- la solución de `FOR_TA` pasa 16 de 16;
- el visor funciona servido por la terminal de Rascal y abierto en Chrome, y
  `guardar` escribe la traza en JSON.

Falta probar el visor dentro del panel de VS Code, y en Windows.
