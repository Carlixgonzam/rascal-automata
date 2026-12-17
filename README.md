# rascal-automata

A VS Code extension for writing finite automata, regular expressions,
pushdown automata, Turing machines, grammars and SIMP programs in `.auto`
files. Mistakes are marked while you type, results appear beside each run,
and a window next to the editor shows execution one step at a time.

It is meant as a replacement for GOLD in a programming languages course, and
it is written in [Rascal](https://www.rascal-mpl.org).

![A pushdown automaton running the word abcba step by step](docs/images/viewer.gif)

```
nfa End0Or1
  start A
  final D
  A -> B, C
  B -1-> D
  C -0,1-> C
  C -0-> D

regex Ends0 = (0|1)*0 | 1

run End0Or1 "1", "10", "11"
check End0Or1 = Ends0
```

The language is described in [docs/language.md](docs/language.md), and the
`examples` folder has nine files, from a first DFA to SIMP programs. In
VS Code, **Automata: Open Example** in the command palette opens them.

[Cómo funciona Automata](https://carlixgonzam.github.io/rascal-automata/como-funciona.html)
explains the design and the code, in Spanish.

## Trying it

Install [Automata](https://marketplace.visualstudio.com/items?itemName=carlixgonzam.automata)
from the VS Code Marketplace, open a folder, and create a file ending in
`.auto`. It needs VS Code 1.90 or newer, and Java 11 or newer, which it
downloads the first time if it is missing.

The `.vsix` file is also in the
[latest release](https://github.com/Carlixgonzam/rascal-automata/releases/latest);
install it with **Extensions: Install from VSIX...**.

To build the `.vsix`:

```
cd extension
npm ci
npm run vsix
```

`./test.sh` runs the tests of the language, and `npm test` inside
`extension` runs the extension in a separate copy of VS Code.

## Credits

Built with Rascal and its language server library; graphs are drawn with
`vis::Graphs`, the graph library of Rascal, which uses Cytoscape.js. The Turing machine notation and the examples in
`test/files/turing.auto` come from GOLD, by Alejandro Sotelo at Universidad de
los Andes, and the pushdown automata follow the course slides.

## License

BSD 2-Clause, see [LICENSE](LICENSE).
