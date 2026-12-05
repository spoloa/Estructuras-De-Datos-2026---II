# Campus referencias: registro de fotos y referencias por nodo

Este archivo guarda, por nodo, las **referencias reales** (fotos / internet) que el usuario
va enviando para rehacer los mapas, con un **Estado** de avance. El usuario sigue mandando
fotos y no puede adjuntar muchas a la vez, asi que estas entradas se **refinan nodo por nodo**:
cuando llegue una foto nueva, se actualiza `Referencias` y, si ya se dibujo, se sube el `Estado`.

Estados posibles: `pendiente` -> `en progreso` -> `listo`. El id y la key coinciden con
`campus-nodos.md` / `CampusData.gd`.

**Esta iteracion (realineacion del arte interior a los vecinos reales):** sobre la
cuadricula ya corregida de la pasada anterior, esta vez SI se **reescribio el arte interior
de las 32 salas** en `CampusLayouts.gd`. Antes la cruz de senderos (eje central) llegaba a
los cuatro bordes en TODAS las salas, aunque solo algunos lados tuvieran vecino; ahora cada
sala "abre" exactamente por los lados N/S/E/O que corresponden a sus vecinos ortogonales
reales, y los lados muertos (sin vecino) quedan visualmente **cerrados** con edificios,
muros o arbolado. El corredor central de combate sigue libre de solidos: el jugador puede
cruzar y disparar por el centro, y los cierres de los lados muertos van en el perimetro. La
lista de lados abiertos por nodo esta en la columna "abre (lados)" de `campus-nodos.md` y
coincide con el volcado por sala del validador (el validador comprueba, sala por sala, que
cada brazo abierto corresponde a un vecino real y que todo vecino tiene su brazo abierto).
Tambien se corrigieron los comentarios de cabecera stale de `observatorio` (celda `(3,4)`)
e `icn` (celda `(1,1)`). No se renombro ninguna clave de layout, no se cambio la cuadricula
de `CampusData.gd` y no se toco el DSL. Los nodos con un hito reconocible quedan en `listo`;
los hechos con conocimiento general del campus (sin foto especifica aun: `agrarias`,
`labs_ing`, `hemeroteca`, `ciencias`, `humanas`, `bosque`, `zona_deportiva`, `jardines26`,
`porteria_45`, `porteria_cra45`) quedan en `en progreso` y se refinaran cuando el usuario
mande mas fotos.

**Decision sobre `icn` (nodo 6):** se **mantiene en `(1,1)`** (no se reubica). En el campus
real, el Instituto de Ciencias Naturales / Biologia se ubica hacia el occidente-norte, entre
arbolado denso y cerca de Veterinaria/Agronomia (Ciencias Agrarias). La celda `(1,1)` es
coherente con eso: queda en la columna occidental (x=1), contigua por el sur a `medicina`
`(1,2)` -que a su vez linda con `veterinaria` `(1,3)` y `agrarias` `(0,2)`-, es decir dentro
de ese mismo cluster occidental-norte. Sus vecinos derivados son N `estadio`, S `medicina`,
E `ciencias`; el lado O (occidente) queda cerrado con arbolado denso en el layout, fiel a la
descripcion "bloques bajos entre arboles". Mover `icn` a otra celda libre no mejoraria la
fidelidad y arriesgaria la conectividad del grafo, asi que se conserva con esta
justificacion.

---

## 0 plaza_che (Plaza Central / Plaza Che)
- Estado: listo
- Celda/vecinos (corregidos): `(3,2)` START; vecinos: 10 auditorio, 16 enfermeria, 17 uriel, 22 biblioteca.
- Referencias: sin foto especifica aun; usar la disposicion actual como base (plaza empedrada, fuente, estatua, bibliotecas y torre alrededor).
- Notas de implementacion: esplanada de ladrillo; Auditorio Leon de Greiff como `poly` blanco bajo con `mural` del Che; Torre de Enfermeria como `building2` de 10 pisos; Registro/Matricula como `roof` oscuro; jardineras (`planter`) y fuente al centro; corredor central libre de solidos.

## 1 porteria_26 (Porteria de la Calle 26 / jefe)
- Estado: listo
- Celda/vecinos (corregidos): `(3,5)` BOSS; vecinos: 5 observatorio, 30 porteria_cra45, 31 jardines26.
- Referencias: acceso sur sobre Av. El Dorado; porteria baja, Filosofia y Lenguas Extranjeras al fondo.
- Notas de implementacion: portico del CUB como dosel `metalroof` en voladizo; plaza de ladrillo con mural de piso; glorieta con fuente; Filosofia (`building2` techo `clay` roja) y Lenguas Extranjeras (`building2`). Es la puerta del jefe (tanqueta): centro muy amplio y libre de solidos.

## 2 estadio (Estadio Alfonso Lopez)
- Estado: listo
- Celda/vecinos (corregidos): `(1,0)`; vecinos: 3 zona_deportiva (E), 6 icn (S).
- Abre (lados): S, E. Lados **N y O cerrados** (borde norte/occidental del campus).
- Referencias: vista aerea del ovalo con pista de atletismo roja y cancha de pasto (pitch) al centro; graderias laterales.
- Notas de implementacion: `ell` concentricas (pista rojo-ladrillo / infield / cancha `pitch`) + graderias (`bleachers` verticales).

## 3 zona_deportiva (Zona Deportiva y Diamante de Beisbol)
- Estado: en progreso
- Referencias: canchas de futbol, antiguo diamante de beisbol y potreros del norte.
- Notas de implementacion: canchas `fill pitch` + `diamond` de beisbol + gradería (`bleachers` horizontal); potreros arbolados con `trees`.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 4 cyt (Edificio de Ciencia y Tecnologia)
- Estado: listo
- Referencias: techos circulares verdes / cupulas del CyT y un bloque en L con escaleras.
- Notas de implementacion: dos bloques en L (`building2`) + 3 cubiertas verdes CIRCULARES (`greenroof` variant `dome`) + escalera (`stairs`) + parqueo.

## 5 observatorio (Observatorio Astronomico Nacional)
- Estado: listo
- Celda/vecinos (corregidos): `(3,4)` zona Nucleo central; vecinos: 1 porteria_26, 22 biblioteca, 26 bosque, 28 espejo. **Corregido:** estaba mal ubicado en el extremo norte; es un pequeno edificio historico con cupula junto al eje central, al sur/SE de la plaza.
- Abre (lados): N, S, E, O (cuatro vecinos: 22 biblioteca al N, 1 porteria_26 al S, 28 espejo al E, 26 bosque al O).
- Referencias: cupula historica sobre base de ladrillo, rodeado de jardines, junto al eje central al sur de la plaza.
- Notas de implementacion: base de ladrillo (`roof`/`fill brick`) con cupula (`ell` plateada); jardines con `garden`/`trees`.

## 6 icn (Instituto de Ciencias Naturales / Biologia)
- Estado: listo
- Celda/vecinos (corregidos): `(1,1)` zona Ciencias e ingenieria; vecinos: 2 estadio (N), 9 ciencias (E), 15 medicina (S). **Decision:** se mantiene en `(1,1)` (ver nota "Decision sobre icn" arriba); queda en el cluster occidental-norte, contiguo a `medicina`/`veterinaria`/`agrarias`, fiel al campus real.
- Abre (lados): N, S, E. El lado **O (occidente) queda cerrado** con arbolado denso.
- Referencias: bloques bajos de Biologia / ICN entre arbolado muy denso.
- Notas de implementacion: bloques bajos (`roof` horizontales) casi cubiertos por `trees` de alta densidad; el borde O se tapa con `trees` para cerrar el lado sin vecino.

## 7 agrarias (Facultad de Ciencias Agrarias)
- Estado: en progreso
- Celda/vecinos (corregidos): `(0,2)`; vecinos: 14 hemeroteca, 15 medicina.
- Referencias: parcelas, invernaderos y potreros al occidente.
- Notas de implementacion: `fill dirt`/`garden` en parcelas; invernaderos con `bldg greenhouse`.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 8 veterinaria (Medicina Veterinaria y Zootecnia)
- Estado: listo
- Referencias: techos rojos en U (vista aerea) y corrales.
- Notas de implementacion: techos rojos en U con `poly`/`roof` en forma de U; corrales con `fence`.

## 9 ciencias (Facultad de Ciencias)
- Estado: en progreso
- Referencias: sin foto especifica aun; bloques de quimica/fisica/matematicas al norte de la plaza.
- Notas de implementacion: bloques blancos/ladrillo simples; dejar sendero central.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 10 auditorio (Auditorio Leon de Greiff)
- Estado: listo
- Referencias: gran muro de murales sobre la plaza (Monumento Nacional).
- Notas de implementacion: usar `mural` ancho sobre la fachada que da a la plaza.

## 11 ingenieria (Edificio 401 Julio Garavito)
- Estado: listo
- Referencias: bloque largo con celosias blancas, ventanal central, plaza en ladrillo con un arbol y cicloparqueaderos.
- Notas de implementacion: barra 401 blanca con cubierta en SERRUCHO (`sawtooth`) + ventanal/celosia (`poly`); plaza `fill brick` con `tree` central y `props bike`.

## 12 labs_ing (Laboratorios y patios tecnicos de Ingenieria)
- Estado: en progreso
- Referencias: talleres, patios y laboratorios pesados.
- Notas de implementacion: galpones (`roof` grises) + patios en `concrete`/`asphalt`.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 13 museo_arq (Museo de Arquitectura Leopoldo Rother)
- Estado: listo
- Referencias: edificio de Arquitectura junto a la Carrera 30.
- Notas de implementacion: volumen modernista en ladrillo/concreto; andenes claros.

## 14 hemeroteca (Hemeroteca Nacional)
- Estado: en progreso
- Referencias: archivo de prensa al occidente, rodeado de potreros.
- Notas de implementacion: bloque sobrio; prados `lawn`/`trees` alrededor.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 15 medicina (Facultad de Medicina)
- Estado: listo
- Referencias: bloque largo con parqueadero.
- Notas de implementacion: bloque largo (`roof` horizontal) + `fill asphalt` con `props car`.

## 16 enfermeria (Torre de Enfermeria)
- Estado: listo
- Referencias: torre blanca que delimita el occidente de la plaza.
- Notas de implementacion: torre blanca alta (`building2` 10 pisos) + facultad + centro de simulacion + jardin de flores.

## 17 uriel (Edificio Uriel Gutierrez)
- Estado: listo
- Referencias: edificio administrativo al oriente de la plaza.
- Notas de implementacion: gran volumen (`building2`) con patio interior de ladrillo escalonado; acceso con `stairs`; alas decorativas.

## 18 economicas (Facultad de Ciencias Economicas)
- Estado: listo
- Referencias: patios en ladrillo con arcadas de arcos redondos, escalera monumental en ladrillo, y un busto en un jardin de ladrillo. (Economia 310/311: techos irregulares.)
- Notas de implementacion: dos alas de ladrillo (`building2` techo `clay`) con ARCADAS blancas de arco de medio punto (`arcade`); escalera monumental (`stairs`); patio-jardin con busto (`statue`) y jardineras (`planter`).

## 19 porteria_45 (Porteria Carrera 30 / Calle 45)
- Estado: en progreso
- Referencias: acceso oriental sobre la Carrera 30.
- Notas de implementacion: `street` vertical + porteria baja; `fence`.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 20 bienestar (Bienestar / Comedor Central)
- Estado: listo
- Referencias: techo a dos aguas verde musgo, columnata al frente y graderias de ladrillo.
- Notas de implementacion: Comedor Central con cubierta verde musgo a DOS AGUAS (`greenroof` variant `gable`); columnata al frente (`arcade`); GRADERIAS de ladrillo (`bleachers`).

## 21 ancizar (Edificio Manuel Ancizar)
- Estado: listo
- Referencias: edificio emblematico de volumen blanco.
- Notas de implementacion: gran volumen blanco emblematico (`building2` 7x12) + fuente central + alas decorativas.

## 22 biblioteca (Biblioteca Central Gabriel Garcia Marquez)
- Estado: listo
- Referencias: Edificio 102 con cubierta de vidrio sobre el vestibulo, frente a la plaza.
- Notas de implementacion: Ed.102 gran volumen (`building2`) con cubierta de VIDRIO sobre el vestibulo (`metalroof` decorativo) + escalera; borde con la Av. El Dorado.

## 23 humanas (Facultad de Ciencias Humanas)
- Estado: en progreso
- Referencias: edificios de humanidades al sur de la plaza.
- Notas de implementacion: bloques de ladrillo (`building2` techo `clay`) + volumen curvo (`ell`) + pozo de agua estilo Salmona (`ell` concentricas azul); senderos `path`.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 24 derecho (Facultad de Derecho)
- Estado: listo
- Referencias: fachada blanca art-deco con murales rojo/negro; vista aerea con techo rojo en U.
- Notas de implementacion: fachada blanca con `mural` rojo/negro; techo rojo en U con `poly`/`roof`.

## 25 artes (Facultad de Artes 303C y Conservatorio)
- Estado: listo
- Referencias: dos bloques de concreto gris claro con vidrio negro y un patio de cesped rayado con escaleras.
- Notas de implementacion: dos `roof`/`poly` gris claro; vidrio negro con `bldg glass` oscurecido; patio con `fill lawn` rayado y `stairs`.

## 26 bosque (Bosque de la UN)
- Estado: en progreso
- Referencias: zona arbolada con senderos.
- Notas de implementacion: `trees` muy densos con `path dirt` serpenteante.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 27 coliseo (Coliseo y Polideportivo)
- Estado: listo
- Referencias: cubierta abovedada con cerchas y lucernarios blancos, canchas de baloncesto, concha acustica de madera.
- Notas de implementacion: cubierta METALICA con rejilla de lucernarios (`metalroof`); concha acustica de madera (`poly` marron); `fill court`; polideportivo.

## 28 espejo (Espejo de Agua)
- Estado: listo
- Referencias: gran piscina/espejo de agua circular en ladrillo con anillo elevado (estilo Rogelio Salmona).
- Notas de implementacion: `ell`/`pond` circular de agua con anillo de ladrillo (`ell` concentricas en `#ladrillo`).

## 29 capilla (Capilla Cristo Maestro y Jardines)
- Estado: listo
- Referencias: nave con gran mural figurativo en el frontis (gable) y campanario de ladrillo perforado sobre un sendero de jardin.
- Notas de implementacion: nave con frontis a dos aguas (`building2` techo `gable`) + `mural` figurativo; campanario de ladrillo (`building2` alto, decorativo); jardin con sendero recto (`path`); borde Calle 26.

## 30 porteria_cra45 (Porteria Carrera 45)
- Estado: en progreso
- Referencias: acceso occidental sobre la Carrera 45.
- Notas de implementacion: `street` vertical oeste + porteria baja; `fence`.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## 31 jardines26 (Jardines de la Calle 26)
- Estado: en progreso
- Referencias: jardines y andenes junto a la Avenida El Dorado.
- Notas de implementacion: `garden`/`trees`/`flowers` con andenes `stone`.
- Nota: hecho con referencia general del campus (sin foto especifica aun); se refina cuando llegue una foto.

## Posgrados / Salmona (sin nodo propio aun)
- Estado: pendiente
- Referencias: Edificio 225 de Posgrados (Rogelio Salmona): volumenes de ladrillo curvos y un anfiteatro circular.
- Notas de implementacion: si se asigna a un nodo, usar `ell`/`poly` curvos en ladrillo y un anfiteatro circular con `ell` concentricas; registrar aqui cuando se decida el nodo.

## Biblioteca Digital / Repositorio (sin nodo propio aun)
- Estado: pendiente
- Referencias: bloque cuadrado blanco con patio y accesos simetricos.
- Notas de implementacion: si se asigna a un nodo, `bldg` blanco cuadrado con patio central y `stairs` simetricas; registrar aqui cuando se decida el nodo.

## Registro y Matricula "La Perola" (hito dentro de plaza_che)
- Estado: en progreso
- Referencias: gran techo rectangular oscuro con patio interior de ladrillo escalonado.
- Notas de implementacion: ya aparece como `roof` oscuro "REGISTRO Y MATRICULA" en `plaza_che`; refinar con patio de ladrillo escalonado cuando llegue foto.
