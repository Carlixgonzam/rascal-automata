module retos::MiLenguaje

extend lab::Lab;
import ParseTree;
import String;

layout Blanco = [\ \t\n\r]* !>> [\ \t\n\r];

lexical Num = [0-9]+ !>> [0-9];

// reto 3: Id y palabras reservadas

syntax Prog = {Stmt ";"}+ sentencias;

syntax Stmt
  = Exp
  // reto 3: val
  ;

// reto 1
syntax Exp
  = Num
  | "(" Exp ")"
  | Exp "+" Exp
  | Exp "-" Exp
  | Exp "*" Exp
  // reto 3: Id
  // reto 4: true, false, \<, \>, if
  ;

Conf paso(<[Prog p, *c], r, m>) = <[ s | Stmt s <- p.sentencias ] + c, r, m>;

Conf paso(<[Stmt s:(Stmt) `<Exp e>`, *c], r, m>) = <[e, *c], r, m>;

Conf paso(<[Exp e:(Exp) `<Num n>`, *c], r, m>) = <c, [toInt("<n>"), *r], m>;

Conf paso(<[Exp e:(Exp) `<Exp a> + <Exp b>`, *c], r, m>) = <[a, b, "+", *c], r, m>;
Conf paso(<["+", *c], [int y, int x, *r], m>) = <c, [x + y, *r], m>;

// reto 2: -, * y paréntesis

// reto 3: val y nombres

// reto 4: true, false, \<, \>, if
