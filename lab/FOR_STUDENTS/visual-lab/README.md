# Laboratorio visual de Rascal

Aquí vas a escribir un lenguaje pequeño en Rascal: su gramática y la máquina
abstracta que lo ejecuta, como la de las diapositivas de semántica operacional.
Todo lo que escribes es Rascal. El laboratorio solo te deja **ver** lo que hace tu
código:

- `explorar` dibuja los árboles que construye **tu** gramática. Si es ambigua,
  los muestra lado a lado.
- `animar` corre **tu** máquina paso a paso, con el árbol, las dos pilas y la
  memoria. Si a tu máquina le falta una regla, se detiene y te dice cuál.

Son cuatro retos. Cada uno agrega algo al mismo archivo,
`src/retos/MiLenguaje.rsc`, y tiene pruebas que dicen si quedó listo.

## Reto 0: preparar el entorno

Necesitas Java 17 o más nuevo, VS Code y la extensión oficial **Rascal
Metaprogramming Language**.

1. En VS Code, **File → Open Folder…** y elige la carpeta `visual-lab` (esta
   carpeta, no una de más arriba). La extensión reconoce el proyecto por el
   archivo `META-INF/RASCAL.MF`.
2. Abre la paleta de comandos (`Cmd/Ctrl+Shift+P`), busca **Rascal Terminal** y
   abre una terminal de Rascal.
3. Escribe:

   ```rascal
   import retos::MiLenguaje;
   explorar(#Exp, "1+2*3");
   ```

   La primera vez tarda un poco: Rascal está generando el parser de tu
   gramática. Al lado del editor se abre el visor con **2 lecturas** de
   `1+2*3`. Con los botones de paso anterior
   y siguiente (o las teclas ← y →) pasas de una lectura a la otra.

Si ves eso, el entorno funciona. En el cuadro de texto del visor puedes escribir
otra entrada y oprimir **Correr**, sin volver a la terminal.

## Cómo saber si terminaste un reto

```rascal
import retos::Pruebas;
:test
```

Las pruebas se llaman `reto1_...`, `reto2_...`, etc. Un reto está listo cuando
pasan todas las de su número. Cuando una prueba falla, el mensaje dice por qué:
por ejemplo, *falta una regla: tu función paso no tiene un caso para esta
configuración: control = [«2*3»]...*

Después de cambiar `MiLenguaje.rsc`, vuelve a escribir el `import` antes de
probar.

## Reto 1: una gramática sin ambigüedad

`1+2*3` tiene dos árboles, y solo uno es el que esperamos. Arregla la gramática
de `Exp` para que cada texto tenga una sola lectura:

- el producto se agrupa antes que la suma y la resta;
- `8-4-2` se lee `(8-4)-2`.

En Rascal eso se dice con **prioridades** (`>` entre grupos de alternativas: lo
de arriba agrupa primero) y **asociatividad** (`left`, `right`, `non-assoc`):

```rascal
syntax E
  = A
  > left E "^" E
  > left ( E "?" E | E "!" E )
  ;
```

Revisa cada cambio con `explorar`: cuando quede bien, el visor dice
**sin ambigüedad**. Pruebas: `reto1_*`.

## Reto 2: la máquina

Una configuración es `⟨control, resultado, memoria⟩`. En Rascal es una tupla de
dos listas y un mapa. El tope de cada pila es el **primer** elemento de la
lista. Cada regla de las diapositivas se vuelve una línea de `paso`:

| Diapositiva | Rascal |
|---|---|
| ⟨n · c, r, m⟩ → ⟨c, n · r, m⟩ | ``Conf paso(<[Exp e:(Exp) `<Num n>`, *c], r, m>) = <c, [toInt("<n>"), *r], m>;`` |
| ⟨E₁ + E₂ · c, r, m⟩ → ⟨E₁ · E₂ · + · c, r, m⟩ | ``Conf paso(<[Exp e:(Exp) `<Exp a> + <Exp b>`, *c], r, m>) = <[a, b, "+", *c], r, m>;`` |
| ⟨+ · c, n₂ · n₁ · r, m⟩ → ⟨c, n · r, m⟩ | `Conf paso(<["+", *c], [int y, int x, *r], m>) = <c, [x + y, *r], m>;` |

Esas tres ya están en el archivo. Escribe las de `-`, `*` y los paréntesis, y
míralas con:

```rascal
animar(#Exp, paso, "(1+2)*3");
```

Si falta una regla, el visor se detiene en la configuración que no sabe
manejar. Esa configuración es la parte izquierda de la regla que te falta.
Pruebas: `reto2_*`.

## Reto 3: nombres y memoria

Ahora un programa son sentencias separadas por `;`, como
`val x = 4; x * x`.

1. Declara un `lexical Id`: una minúscula seguida de letras y dígitos. Excluye
   las palabras reservadas con `\`:

   ```rascal
   lexical Id = ([a-z] [a-zA-Z0-9]* !>> [a-zA-Z0-9]) \ Reservadas;
   keyword Reservadas = "val";
   ```

2. Agrega la sentencia `val <Id> = <Exp>`, y `Id` como expresión.
3. Escribe sus reglas. `val x = E` evalúa `E` y guarda el valor en la memoria:
   `m + (x: v)`. Un nombre lee la memoria: `m["<x>"]`. Pista: guarda el nombre
   `"<x>"` en la pila de resultados mientras se evalúa `E`, como hace `:=` en
   SIMP.

```rascal
animar(#Prog, paso, "val x = 4; val y = x + 1; x * y");
```

El botón **Siguiente escritura** salta a los pasos que cambian la memoria.
Pruebas: `reto3_*`.

## Reto 4: booleanos e if

Agrega `true`, `false`, las comparaciones `<` y `>`, y
`if <Exp> then <Exp> else <Exp>` como expresión. En el archivo, `<` y `>` se
escriben `\<` y `\>`.

- Con `explorar`, mira `if a then b else c + 1`: ¿el `+ 1` pertenece al `else`
  o a todo el `if`? Decide con prioridades que pertenece al `else`.
- Para la máquina, sigue las diapositivas: se evalúa la condición, las dos
  ramas esperan en la pila de resultados, y el marcador `"if"` elige una.

Pruebas: `reto4_*`.

## Errores comunes

**`internal error ... hasNext or match called before initMatch`.** A un patrón
entre comillas invertidas le falta `Exp e:` delante. Escribe
``Exp e:(Exp) `<Exp a> * <Exp b>` ``, no solo ``(Exp) `<Exp a> * <Exp b>` ``.
Sin esa etiqueta, el intérprete de Rascal se cae cuando el tope de la pila de
control es un marcador como `"+"` en vez de un árbol.

**`tu gramática no espera «x» en la posición n`.** El texto no se puede leer con
tu gramática. Míralo con `explorar` y revisa la regla que debería aceptarlo.

**`tu gramática es ambigua`.** Vuelve a `explorar`: el visor muestra las
lecturas posibles.

**`Undeclared variable: explorar`.** Falta `import retos::MiLenguaje;` en la
terminal.

**El visor muestra algo viejo, o aparece ambigüedad que ya arreglaste.** Cierra
la terminal de Rascal y abre una nueva. Si importas dos módulos que definen
`Exp`, Rascal junta sus gramáticas en la misma terminal.

**La terminal se demora la primera vez.** Está generando el parser. Espera un
minuto antes de suponer que algo falló.

## Llevarlo a tu proyecto

Para usar el laboratorio con otro lenguaje, copia a la carpeta de fuentes de ese
proyecto la carpeta `src/lab` y los archivos `src/visual-lab-*`. Luego, en tu
módulo:

```rascal
extend lab::Lab;
```

`explorar(#TuNoTerminal, texto)` funciona con cualquier gramática.
`animar(#TuNoTerminal, paso, texto)` funciona con cualquier función `paso` que
reciba y devuelva una `Conf`.

## Licencias

Los grafos se dibujan con `vis::Graphs` de Rascal, que usa Cytoscape.js y cytoscape-dagre (licencia MIT), ver
`THIRD-PARTY-NOTICES.txt`.
