# Asedio Arcano

Duelo de runas para los viajes en grifo o murciélago de WoW Forever. Un juego de bloques que
caen, con runas de las escuelas de magia: limpia líneas para mandar escombros al rival.

- **Soldados:** las piezas están hechas de soldados de 8 razas (humano, enano, gnomo, elfo de la noche, orco, no-muerto, tauren, trol): la raza va por columna y la túnica es del color de la pieza. Al limpiar una línea, sus soldados salen corriendo a la carga hacia el tablero rival. El arte se genera con `tools/sprites` (`go run . ../../AsedioArcano`).
- **Modos:** 1v1 en fila (contra otro jugador con el addon), contra el bot (3 niveles),
  récord en 2 minutos y asedio en grupo.
- **Jugar con un amigo:** la fila avisa por un canal oculto, a tu grupo y a tu hermandad. Para retar a alguien directo: `/asedio retar Nombre Apellido` (o selecciónalo y escribe
  `/asedio retar`). Los dos necesitan la misma versión. En WoW Forever las cuentas de prueba y de
  veterano no pueden mandar mensajes de addon.
- **En vuelo:** el botón del Asedio, al lado del Orbe de Dalaran (arrastrable), crece bajo el
  temporizador del vuelo. Al aterrizar la partida no se corta.
- **Teclas:** ← → mover · ↓ bajar · ↑/X girar · Z girar al revés · Espacio soltar ·
  C o Mayús guardar · Esc esconder. Botón «Menú» para cambiar de modo a mitad.
- **Comandos:** `/asedio`, `/asedio fila`, `/asedio bot`, `/asedio solo`, `/asedio grupo`,
  `/asedio retar Nombre`, `/asedio red` (diagnóstico de la fila), `/asedio salir`, `/asedio sugerir`.

## Instalar

Copia la carpeta `AsedioArcano` a `World of Warcraft\_forever_\Interface\AddOns`.

## Tests

```
cd tools/luatest
go run . ../../AsedioArcano ../tests.lua
go run . ../../AsedioArcano ../keys.lua
```

## Licencia

MIT (ver `LICENSE`).
