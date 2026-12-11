module retos::Pruebas

import lab::Lab;
import retos::MiLenguaje;

test bool reto1_productoAntesQueSuma() = lecturas(#Exp, "1+2*3") == 1;
test bool reto1_restaPorLaIzquierda() = lecturas(#Exp, "8-4-2") == 1;
test bool reto1_sumasLargas() = lecturas(#Exp, "1+2+3+4") == 1;
test bool reto1_parentesis() = lecturas(#Exp, "(1+2)*3") == 1;

test bool reto2_numero() = ejecutar(#Exp, paso, "42").resultado == [42];
test bool reto2_precedencia() = ejecutar(#Exp, paso, "1+2*3").resultado == [7];
test bool reto2_asociatividad() = ejecutar(#Exp, paso, "8-4-2").resultado == [2];
test bool reto2_parentesis() = ejecutar(#Exp, paso, "(1+2)*3").resultado == [9];

test bool reto3_identificadores() = lecturas(#Prog, "val total2 = 1; total2") == 1;
test bool reto3_valNoEsNombre() = lecturas(#Prog, "val val = 1") == 0;
test bool reto3_leerMemoria() = ejecutar(#Prog, paso, "val x = 4; x * x").resultado == [16];
test bool reto3_memoriaFinal() = ejecutar(#Prog, paso, "val x = 4; val y = x + 1").memoria == ("x": 4, "y": 5);

test bool reto4_elseConSuma() = lecturas(#Exp, "if a then b else c + 1") == 1;
test bool reto4_comparacion() = ejecutar(#Exp, paso, "2*3 \> 5").resultado == [true];
test bool reto4_ramaThen() = ejecutar(#Prog, paso, "val a = 9; val b = 7; if a \> b then a else b").resultado == [9];
test bool reto4_ramaElse() = ejecutar(#Exp, paso, "if 1 \> 2 then 10 else 20 + 1").resultado == [21];
