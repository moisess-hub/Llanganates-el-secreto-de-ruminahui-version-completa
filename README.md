# Llanganates: El Secreto de Rumiñahui (version final)

Integrantes: Germán Chele (Capitán), Doménica Nicole Sanchez, Elizabeth Abigail Carriel, Salazar Vargas Moisés.

Controles: mover a Rumiñahui con W A S D / flechas / clic en el suelo · atacar: acercarse a un enemigo (el 3.er golpe seguido es más fuerte) · defender: mantener ESPACIO · curar: tocar las hierbas verdes.

## Control manual del escuadrón
Los guerreros aliados (Waman, Puma y Kuntur) **no atacan solos**: solo actúan según tus órdenes. Los enemigos tienen su propia IA (ver más abajo).

| Tecla / acción | Orden |
|---|---|
| **1 · 2 · 3** | Selecciona solo a Waman · Puma · Kuntur. **Mayús + número** suma o quita a la selección. **0** selecciona a todos. (Al empezar están los tres seleccionados.) |
| **F** | **Seguir**: los seleccionados siguen a Rumiñahui en formación (cuña detrás de él). No atacan. |
| **G** | **Defender**: los seleccionados mantienen su posición actual con la guardia en alto (misma defensa que ESPACIO: reciben un 60 % menos de daño). No atacan; si algo los desplaza, vuelven a su puesto. |
| **H** | **Reagrupar**: TODOS (estén o no seleccionados) corren junto a Rumiñahui; al llegar pasan a *Seguir*. |
| **Clic sobre un enemigo** | **Atacar**: los seleccionados rodean a ese enemigo (cada uno por un lado, sin apilarse) y solo lo golpean a él. Al derrotarlo vuelven a su orden anterior (Seguir o Defender). Un clic en el suelo sigue moviendo a Rumiñahui. |

Cualquier orden cancela la anterior (por ejemplo, F o G en mitad de un ataque abandonan la persecución).

**Cómo se ve el estado**
- Etiqueta sobre cada guerrero: su número y su orden (*Sigue* verde · *Defiende* azul · *Reagrupa* dorado · *Ataca* rojo). Borde celeste = seleccionado.
- Anillo celeste en el suelo bajo los guerreros seleccionados.
- El enemigo señalado muestra una retícula roja giratoria y una línea punteada roja lo une con cada atacante.
- Panel de escuadrón en la esquina superior izquierda: número, orden (con el nombre del objetivo al atacar) y vida de cada guerrero; la fila se ilumina si está seleccionado.

**Cómo está hecho** (sin scripts nuevos): `personaje.gd` guarda la orden de cada guerrero (`orden`, `objetivo_orden`, `punto_defensa`, `seleccionado`) y la obedece en `mover_escuadron()`, reutilizando `mover()`, `atacar()`, `objetivos_en_contacto()` y `separarse_de_aliados()` (que para el escuadrón separa con más margen y fuerza). `main.gd` lee teclas y clics (`_unhandled_input`), reparte las órdenes (`ordenar()`, `ordenar_ataque()`, `seleccionar()`) y dibuja el panel.

## IA de los enemigos (Orden 4)
Los 4 enemigos piensan solos y **cada tipo pelea distinto**. Todo está en `personaje.gd`, sección "IA de los enemigos"; los números de cada tipo están juntos en la tabla `PERFILES` (arriba del archivo) para poder ajustarlos sin tocar la lógica.

| Enemigo | Perfil | Cómo pelea |
|---|---|---|
| Soldado | `tanque` | El más duro (240 de vida). Va por Rumiñahui, casi no retrocede y, herido (≤ 60 %), levanta la guardia 1,3 s (recibe un 60 % menos) mientras espera su turno. |
| Guardia español | `flanqueador` | Rápido. Golpea y se aparta/rodea (*golpea y huye*), prefiere a los guerreros heridos y se aparta si lo rodean. |
| Arcabucero | `arcabucero` | Dispara fuerte de lejos (alcance 175). Mantiene la distancia y retrocede si se le acercan; si lo acosan mucho rato, se planta y dispara. |
| Tirador | `tirador` | Dispara más seguido pero más flojo. Se fija en los débiles más que en Rumiñahui. |

Qué hace cada enemigo, en este orden, 60 veces por segundo (`pensar_enemigo()`):
1. **Detecta** a Rumiñahui y a los guerreros dentro de su radio de visión (600-720 px). Si no ve a nadie, avanza con cautela (55 % de velocidad). Cuando hieren a un enemigo, todos se alertan 8 s y ven a todo el mundo.
2. **Elige objetivo** (se reevalúa cada ~1 s): puntúa por distancia, prefiere a los heridos, a Rumiñahui (según el perfil), evita a quien ya está cubriéndose y reparte el ataque para no ir todos por el mismo.
3. **Persigue** hasta su alcance. Los cuerpo a cuerpo se reparten en abanico alrededor del objetivo (no se apilan); todos se separan de sus compañeros.
4. **Avisa antes de golpear**: queda quieto 0,28-0,55 s con un **aro rojo** (y una línea de puntería los que disparan). Si te apartas a tiempo, falla. Aturdirlo con Q cancela el golpe.
5. **Espera entre ataques**: cada golpe tiene su enfriamiento y después una pausa en la que se aparta y rodea, así no recibe golpes seguidos.
6. **Reposiciona y se retira**: si lo rodean dos o más, se aparta ~1 s (cada 4 s como mucho). Con poca vida (18-35 % según el perfil) se retira 2-3 s hacia sus compañeros (cada 8 s como mucho). Si lo acorralan contra el borde, se defiende a golpes.
Sobre el enemigo se lee lo que hace: *¡Va a golpear!* · *Se retira* · *Se cubre*.

**Equilibrio**: enemigos con más vida que antes (Soldado 240, Guardia 190, Arcabucero 150, Tirador 130); los guerreros aliados pegan algo menos (9-14, cada 1,3 s) para que Rumiñahui sea quien más daño hace; las habilidades siguen con sus recargas y energía. Rumiñahui solo no basta: hay que atacar, cubrirse, moverse, usar las habilidades y dirigir al escuadrón.

Habilidades de Rumiñahui (gastan energía; cada una tiene su propia recarga):
| Tecla | Habilidad | Energía | Recarga | Efecto |
|---|---|---|---|---|
| Q | Golpe del Cóndor | 25 | 7 s | Onda expansiva: 28-36 de daño a todos los enemigos cercanos, los empuja y los aturde 0,7 s |
| E | Espíritu de los Andes | 35 | 16 s | 8 s: +45 % velocidad de movimiento, +50 % daño y ataque 20 % más rápido |
| R | Grito de Guerra | 50 | 24 s | 8 s: todo el escuadrón +30 % daño y -30 % daño recibido; recupera el 35 % de su vida |

La energía (máx. 100) se recupera sola (6/s, más rápido al defender) y con cada golpe básico.
Tip: en Godot, menú Depuración -> Formas de colisión visibles, para ver los círculos de colisión.

Proyecto de Godot 4 (renderer Compatibility, necesario para exportar a Web).

## Estructura
```
Llanganates/
├── project.godot        <- archivo que abres con Godot
├── icon.svg
├── .gitignore
├── scenes/
│   └── Main.tscn        <- escena principal (un solo nodo, todo lo demás se crea por código)
├── scripts/
│   ├── main.gd          <- interfaz (HUD) + reglas del juego + reparto de órdenes al escuadrón
│   ├── personaje.gd     <- dibujo, vida, movimiento, COLISIONES, energía, habilidades (Q E R) y obediencia de órdenes del escuadrón
│   ├── efectos.gd       <- efectos visuales de combate (ondas, alas, arcos, chispas)
│   ├── ui_andina.gd     <- franja decorativa con motivo escalonado andino (greca) para la interfaz
│   ├── hierba.gd        <- hierba medicinal (colisión que cura)
│   ├── audio_manager.gd <- sistema de audio (autoload)
│   └── fondo.gd         <- montañas, neblina y suelo
├── fuentes/
│   ├── Lora-Bold.ttf    <- letra (licencia libre OFL)
│   └── Lora-OFL.txt
└── docs/                <- aquí exportarás la versión web (GitHub Pages)
    ├── .nojekyll
    └── .gdignore
```

## Probar
1. Abre Godot -> Importar -> selecciona `project.godot` -> Importar y editar.
2. Pulsa F5 (o el botón ▶ de arriba a la derecha).

## Exportar a Web
1. Editor -> Administrar plantillas de exportación -> Descargar e instalar (solo la primera vez).
2. Proyecto -> Exportar... -> Añadir... -> Web.
3. Deja desactivado "Thread Support" / soporte de hilos (si aparece).
4. Ruta de exportación: la carpeta `docs` del proyecto, archivo `index.html`.
5. Exportar proyecto (desmarca "Exportar con depuración" si quieres que pese menos).

## Publicar en GitHub Pages
1. Crea un repositorio público en github.com.
2. Sube TODO el contenido de la carpeta del proyecto (incluida `docs/` con los archivos exportados).
   Recomendado: GitHub Desktop (la web de GitHub solo admite archivos de hasta 25 MB y `index.wasm` suele pesar más).
3. En el repositorio: Settings -> Pages -> Source: "Deploy from a branch" -> Branch: main, carpeta /docs -> Save.
4. Espera 1-3 minutos. El enlace será: https://moisess-hub.github.io/Llanganates-el-secreto-de-ruminahui-version-completa/


## Audio
Todo el audio es original y está sintetizado para este proyecto (ver `herramientas_audio/`, Python + numpy/scipy; no usa muestras ni melodías de terceros).

```
audio/
├── musica/      musica_exploracion.ogg (misterio, bucle ~80 s) · musica_batalla.ogg (ritmo de huayno, bucle ~71 s)
│                stinger_victoria.ogg · stinger_derrota.ogg
├── ambiente/    ambiente_naturaleza.ogg (viento de páramo, quebrada, grillos; bucle sin costura)
├── sfx/         pasos · combate · objetos · misterio · transiciones · ui · naturaleza (aves y búhos)
└── ambiente_andino_original.wav   (pista anterior; queda como respaldo si faltara la nueva)
```
Instrumentos: quena, zampoña, charango, bombo legüero, caja, chajchas, pututu y cuerdas graves. Tonalidad: re menor (cadencia Dm-C-Bb-A).

**Cómo funciona** (`scripts/audio_manager.gd`, autoload `AudioManager`):
- La música arranca sola al abrir el juego (tema de exploración), pasa por fundido cruzado al tema de batalla al pulsar "¡Comenzar!", suena una fanfarria/lamento al terminar y vuelve al tema de exploración.
- El AudioManager no pertenece a la escena, por eso la música NO se reinicia al recargar la escena. Pedir la pista que ya suena no la reinicia.
- Buses (`default_bus_layout.tres`): `Musica`, `Efectos` (con algo de reverberación) y `Ambiente`, más un limitador en `Master`. Los controles deslizantes de la esquina superior derecha ajustan cada volumen por separado y se guardan en `user://ajustes_audio.cfg`. El botón "Música" silencia sin detener la pista.
- Efectos posicionales (`AudioStreamPlayer2D`): golpes, disparos, pasos, aves y búhos se oyen hacia el lado de la pantalla donde ocurren. Efectos globales (`AudioStreamPlayer`): interfaz, hierba, transiciones, misterio.
- Para regenerar los sonidos: `python herramientas_audio/run_music.py salida/` y `python herramientas_audio/run_sfx.py salida/` (convertir con ffmpeg a OGG q5 / copiar los WAV).

## Cambios de esta versión preliminar
- Se aumentó el grupo enemigo a cuatro combatientes: dos soldados de combate cercano y dos tiradores.
- Se ajustaron sus estadísticas para ofrecer un desafío mayor sin inflar excesivamente la vida.
- (Sustituido por el control manual del escuadrón, ver arriba.) Antes los aliados elegían objetivo solos.
- Rumiñahui tiene un ataque especial con Q: inflige 34 puntos de daño a un enemigo cercano y tiene 7 segundos de recarga.
- Se añadió música ambiental original y un botón para activarla o desactivarla.
- Nuevo sistema de audio: música andina original (exploración y batalla), fanfarria y lamento finales, efectos de pasos, combate, hierbas, transiciones y ambiente natural; volúmenes separados de música, efectos y ambiente.
- **Control manual del escuadrón**: F seguir · G defender · H reagrupar · clic en un enemigo para atacar · 1, 2, 3 para seleccionar guerreros. Los aliados ya no atacan automáticamente; muestran su orden sobre la cabeza y en un panel, marcan su objetivo y se reparten alrededor del enemigo sin amontonarse.
- **IA de los enemigos mejorada** (ver sección arriba): detección, selección de objetivo, aviso de golpe, pausas, retirada, separación y perfiles distintos por tipo. Ajustes de equilibrio en vida y daño de enemigos y aliados.
- Corrección: el control manual del escuadrón estaba descrito pero no conectado en `_physics_process` (los guerreros seguían atacando solos con la IA antigua). Ahora obedecen las órdenes y solo golpean al enemigo ordenado.

## Interfaz (Orden 5)
Estética andina: marrones oscuros, dorados y crema; el turquesa (selección y energía) y la terracota (enemigos) solo acentúan. Una franja escalonada (greca) adorna la banda del título y el panel inferior (`scripts/ui_andina.gd`).

| Dónde | Qué muestra |
|---|---|
| Abajo, centro | **Vida** y **energía** de Rumiñahui (barras con números). |
| Abajo, derecha | Casilleros **Q · E · R**: coste de energía, cortina y segundos de **recarga**, barrita de duración mientras el efecto está activo y, debajo, el estado en palabras (*Lista* · *Recarga* · *Activa N s* · *Sin energía*). Borde dorado = lista · gris = recargando · rojo = falta energía · verde = activa. |
| Arriba, izquierda | **Guerreros**: número, nombre, orden (con el objetivo al atacar), vida en número y barra. Tira turquesa y fila resaltada = seleccionado; marco naranja en la barra = fortalecido por el Grito de Guerra; *Caído* si murió. |
| Arriba, junto al título | **Enemigos restantes** (`vivos / total`) y una columnita por enemigo que se vacía con su vida y se apaga al caer. |
| Abajo, izquierda | Enemigos y hierbas en el campo, y el último mensaje de combate. |

Otros cambios: la pantalla de instrucciones ahora usa **dos columnas** (controles, habilidades con sus números reales leídos de `personaje.gd`, escuadrón y explicación de la pantalla) y, si aun así fuese más alta que la ventana, se reduce sola para mostrarse completa; los clics sobre la banda del título o el panel inferior ya no mueven a Rumiñahui.

## Revisión general (Orden 5)
Hecha **leyendo el código y con comprobaciones automáticas de texto** (corchetes e indentación, funciones/constantes/señales llamadas y existentes, nombres de sonidos y rutas `res://`). **No se ejecutó en Godot**: ver la lista de pruebas pendientes que se entregó junto con esta versión. No se encontraron errores en los sistemas anteriores; no se modificó `personaje.gd`.


## Capítulos 2 y 3 (campaña)
Arranque (F5): **Menu.tscn**, con *Campaña completa*, *Capítulo 2*, *Capítulo 3* y *Demo original* (la misión de siempre, sin cambios de mecánica).

| Capítulo | Pantallas |
|---|---|
| **2 · La leyenda de los Llanganates** | 1. Portada ilustrada · 2. Panorámica de los Llanganates + texto narrativo (fortaleza natural) · 3. Nivel **páramo de la neblina**: lagunas heladas (frenan), barrancos (hieren y frenan), exploradores españoles; al derrotarlos se abre la salida, hay que cruzarla. |
| **3 · Tu escuadrón y el juramento** | 1. Portada ilustrada · 2. Rumiñahui y sus guerreros junto a la fogata + texto del juramento · 3. Nivel **campamento atacado**: emboscada por ambos lados, fogatas que queman, una tienda ardiendo. |

- **Transiciones**: fundido a negro entre todas las pantallas (`campania.gd`, autoload `Campania`).
- **Instrucciones antes de jugar**: la pantalla de siempre, con el texto del nivel y el aviso "Si Rumiñahui muere, la partida termina".
- **Menú de pausa** (ESC o P, `pausa.gd`): pestañas Misión, Controles, Escuadrón y Habilidades; Continuar / Reiniciar nivel / Menú principal. Los números de las habilidades se leen de `personaje.gd`.
- **Personajes diferenciados** (solo dibujo, el combate no cambia): Waman = Guerrero (lanza y escudo con chakana) · Puma = Yachak (bastón ceremonial, poncho verde, espíritus que lo rodean) · Kuntur = Hondero (honda, sombrero y bandolera de explorador).
- **Archivos nuevos**: `scripts/campania.gd`, `historia.gd`, `menu.gd`, `pausa.gd`, `scenes/Menu.tscn`, `scenes/Historia.tscn`, `imagenes/`, `herramientas_arte/`.
- **Archivos modificados**: `main.gd` (nivel según `Campania.nivel`, terreno, salida, final de nivel, pausa), `fondo.gd` (paletas y elementos por nivel), `personaje.gd` (dibujo de los compañeros y `factor_terreno`), `project.godot` (autoload y escena inicial).
- Los datos de cada nivel (textos, posiciones, peligros) están en `campania.gd` → `NIVELES`.
- Imágenes: ilustraciones originales; ver `imagenes/CREDITOS_IMAGENES.txt` para reemplazarlas por fotos de libre uso.
- `docs/` (exportación web) es la de antes y no se regeneró.

## Escena 7 · Los guerreros elegidos (Capítulo 3)
Va justo después de la portada y la pantalla narrativa del Capítulo 3 (`Campania.CAPITULOS[3]["niveles"] = ["guerreros"]`). El campamento atacado sigue cerrando el Capítulo 2.
Usa `Main.tscn`/`main.gd` con los mismos controles, habilidades y combate; **no hay personajes jugables nuevos** y los poderes de Rumiñahui no se tocaron. El guion de la escena vive en `scripts/escena7/guerreros.gd`.

| Tiempo | Qué pasa |
|---|---|
| 0 – 14 s | **Presentación**: cuatro tarjetas de 3,5 s (Rumiñahui, Waman, Puma, Kuntur) con anillo y flecha sobre el guerrero, su oficio y su función en combate. Debajo de cada aliado se lee su rol (GUERRERO · YACHAK · HONDERO). Se ve la reserva de oro que defienden. |
| 14 s | Llegan **dos soldados españoles y un lancero** desde el este. Aparece la lista *Órdenes para el escuadrón* y el contador *Escuadrón en pie: N / 4*. |
| Combate | El jugador coordina con **1 2 3 · F G H · clic**. Los guerreros no atacan solos. La lista se marca al cumplir: **1 + G** (Waman sostiene la línea), **3 + clic en el Lancero** (Kuntur lo derriba), **2 + F** (Puma apoya a Rumiñahui). Si pasan 10 s sin dar ninguna orden, se avisa. |
| Final | Al caer el último enemigo, el escuadrón se reúne (orden *Reagrupar*) y Rumiñahui dice que deben mantenerse unidos para proteger el oro (6 s). Luego, panel de victoria; indica si alguien del escuadrón cayó. |

- **Enemigos** (datos en `campania.gd` → `NIVELES["guerreros"]`): Soldado (125 de vida, perfil *tanque*), Soldado (105, *flanqueador*) y Lancero (115, *flanqueador*, alcance 74). Se crean ocultos y `escena7` los hace entrar a los 14 s.
- **Duración objetivo ~55 s**: 14 s de presentación + combate (se estima 25-35 s si se coordina bien) + 6 s de cierre + el panel. Al terminar, la consola imprime el desglose real (`Escena 7 · presentación … combate … cierre …`) además del tiempo de `Campana`.
- **Cambios en archivos existentes** (mínimos): `campania.gd` (capítulo 3 y datos del nivel), `main.gd` (`preparar_escena_guerreros()` y cuatro avisos a `escena7`), `personaje.gd` (solo `"Lancero": "lancero"` en `CARPETA_SPRITES`).
- Nota: el campamento (final del Capítulo 2) conserva `"numero": 7` interno; ambas escenas registran el 7 en `Campana`.
- **No se ejecutó en Godot** (no hay Godot en el entorno de revisión): se comprobó por lectura del código y verificación automática de sintaxis, referencias y datos.

## Escena 8 · La prueba del escuadrón (Capítulo 3)
Va después de la Escena 7. Guion en `scripts/escena8/paso.gd`.

1. El paso está bloqueado (3,5 s). 2. **F** para avanzar. 3. Aparecen 2 soldados, 1 mosquetero y 1 fraile. 4. **G** para cubrirse de la descarga. 5. **Clic en el Fraile** y combate. 6. La barrera cae y Rumiñahui prepara la última defensa.

- **Fraile**: no ataca; cura 22 de vida cada 5 s (máximo 4 veces), con 1,2 s de aviso que **Q** corta. Recibe solo el 20 % del daño hasta que un guerrero recibe la orden de atacarlo.
- F y G son obligatorias para avanzar en el guion (con recordatorios).
- Duración estimada ~50-55 s; la consola imprime la real (`Escena 8 · duración real`).
- Cambios: `personaje.gd` (perfil `fraile`), `main.gd` (`escena7` pasa a llamarse `guion`, compartido por las Escenas 7 y 8), `campania.gd`.
- Sin probar en Godot: revisado solo por lectura del código.

## Escena 9 · El juramento de Rumiñahui (Capítulo 3)
Va después de la Escena 8. Guion en `scripts/escena9/juramento.gd`.
Juramento narrado (10 s), llegada al paso, 2 soldados + 2 lanceros, a los 8 s un caballero, y el descubrimiento de un ataque mayor.

**Recompensa al ganar: Espíritu del Halcón (Waman), tecla V.** Waman cae sobre su objetivo (o el enemigo más cercano): 35 de daño y aturde 1,2 s; durante 8 s +50 % velocidad, +40 % daño y ataca más rápido. Recarga 22 s. Se guarda en `user://progreso.cfg` y queda disponible en los niveles de la campaña (no en la demo). Q, E y R no cambian.

**Corrección:** la entrega de la Escena 8 había borrado por error `actualizar_escena_cap2()` y `furia_del_condor()` de `main.gd`; ambas están restauradas.

## Bloque final · La huida de Rumiñahui (escena 10), victoria y créditos

Recorrido: Menú → … → Capítulo 3 (Escena 9 · El juramento) → **Continuar** →
`scenes/bloque4/introduccion.tscn` → `scenes/bloque4/Huida.tscn` → pantalla de victoria →
`scenes/bloque4/FinalNarrativo.tscn` → `scenes/Creditos.tscn` → menú principal / salir.
(Para probar solo este bloque: abre `scenes/bloque4/introduccion.tscn` o `Huida.tscn` y pulsa F6.)

| Archivo | Qué hace |
|---|---|
| `scripts/bloque4/huida.gd` | Reglas de la huida: capas de colisión, contador 0/15→15/15, derrota, victoria y audio |
| `scripts/bloque4/generador_obstaculos.gd` | Crea caja café, caja gris y lanzas (máx. 15) y avisa cuando una queda atrás sin tocarla |
| `scripts/bloque4/obstaculo.gd` | Area2D de cada obstáculo (capa 3 "obstaculos", máscara capa 2 "jugador") |
| `scenes/bloque4/HudHuida.tscn` + `hud_huida.gd` | CanvasLayer con el contador, "¡Te han atrapado!" + Reintentar y la pantalla de victoria |
| `scenes/bloque4/FinalNarrativo.tscn` | Texto final con el mismo estilo que la presentación inicial (`intro.tscn`) |
| `scenes/Creditos.tscn` + `scripts/creditos.gd` | Créditos con desplazamiento vertical y botones Volver al menú / Salir |

Capas de física 2D: 1 `mundo` (suelo) · 2 `jugador` (Rumiñahui) · 3 `obstaculos`.
Controles de la huida: ESPACIO / W / ↑ saltar · E romper la caja café (también cuenta como superada).
Audio reutilizado (AudioManager): música `batalla` en la huida, `exploracion` en la intro, texto final y créditos;
`paso_tierra` al saltar/aterrizar, `habilidad_lista` al sumar, `golpe_lanza`/`golpe_maza` + `stinger_derrota` al chocar,
`stinger_victoria` + `tesoro_hallazgo` al ganar, `transicion_escena`, `misterio_revelacion`, `ui_click`/`ui_hover`.


Llanganates; El secreto de Rumiñahui
Un proyecto de PixelPy

DIRECCIÓN Y LIDERAZGO
Dirección y Liderazgo: German Gustavo Chele Ortega

MUNDO Y ARTE 2D
Diseño de Mundo y Arte: Doménica Nicole Sanchez Apolinario, Elizabeth Abigail Carriel Ronquillo

PROGRAMACIÓN Y SISTEMAS
Código: German Gustavo Chele Ortega, Doménica Nicole Sanchez Apolinario, Elizabeth Abigail Carriel Ronquillo, Moisés Alejandro Salazar Vargas

PRUEBAS Y CALIDAD (QA)
Testers: German Gustavo Chele Ortega, Moisés Alejandro Salazar Vargas

AGRADECIMIENTOS
Agradecimientos: German Gustavo Chele Ortega

Gracias por jugar Llanganates; El secreto de Rumiñahui.
PixelPy

