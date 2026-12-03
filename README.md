# Asedio Arcano

Duelo de runas para los viajes en grifo o murciélago de WoW Forever. Un juego de bloques que
caen, con runas de las escuelas de magia: limpia líneas para mandar escombros al rival.

- **Modos:** 1v1 en fila (contra otro jugador con el addon), contra el bot (3 niveles),
  récord en 2 minutos y asedio en grupo.
- **Jugar con un amigo:** la fila avisa a tu grupo, a tu hermandad y a los que estén cerca (en
  Classic los addons no pueden usar un canal propio). Si tu amigo está lejos y no comparten grupo ni
  hermandad, usa `/asedio retar Nombre` (o selecciónalo y escribe `/asedio retar`). Lo más simple:
  hagan grupo y usen `/asedio grupo` o la fila. Tiene que ser del mismo reino y facción.
- **En vuelo:** el botón del Asedio, al lado del Orbe de Dalaran (arrastrable), crece bajo el
  temporizador del vuelo. Al aterrizar la partida no se corta.
- **Teclas:** ← → mover · ↓ bajar · ↑/X girar · Z girar al revés · Espacio soltar ·
  C o Mayús guardar · Esc esconder. Botón «Menú» para cambiar de modo a mitad.
- **Comandos:** `/asedio`, `/asedio fila`, `/asedio bot`, `/asedio solo`, `/asedio grupo`,
  `/asedio retar Nombre`, `/asedio salir`, `/asedio sugerir`.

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
