# Limonada (prototipo)

Juego incremental en primera persona hecho con [Godot 4.6](https://godotengine.org). Objetivo: Steam, para PC.
Esta versión es para un jugador y sirve para comprobar si lo básico divierte.

**Controles:** WASD moverse · Espacio saltar · Mayús correr · E o clic usar · F patada · Q soltar caja / otra semilla · Tab inventario · Esc pausa y ajustes (se pueden cambiar)

## Abrirlo
En Godot 4.6: *Importar* → `project.godot` → F5.

## Cómo está montado
- `scripts/sim.gd`: reglas, precios y equilibrio. Todo cambio pasa por `act()`.
- `scripts/cellar.gd`: reglas del sótano (plantas inventadas, cruces, pedidos, policía).
- `scripts/cellar_view.gd`, `terminal_ui.gd`: la sala y el ordenador viejo.
- `scripts/main.gd`: jugador, interacción y guardado. `hands.gd`: brazo, herramientas y patada. `keys.gd`: controles.
- `scripts/intro.gd`: historia del principio (diálogos y planos).
- `scripts/garden.gd`, `scenery.gd`, `person.gd`, `props.gd`: lo que se ve.
- `scripts/ui.gd`, `sounds.gd`: pantallas y sonido.
- `tools/`: scripts que generan modelos y texturas. Licencias en `CREDITOS.md`.

Las reglas están separadas de los gráficos para el multijugador con amigos de Steam:
el anfitrión ejecutará `Sim` y los demás le enviarán sus acciones. Aún no está hecho.

## Pruebas
```
godot --headless --path . --import
godot --headless --path . --script tests/test_sim.gd
godot --headless --path . --fixed-fps 60 --script tests/play.gd
xvfb-run godot --path . --fixed-fps 60 --script tests/shots.gd -- /tmp inicio,avanzada
```

## Crear el .exe
```
mkdir -p build && godot --headless --path . --export-release Windows build/Limonada.exe
```
