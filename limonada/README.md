# Limonada (prototipo)

Juego incremental en primera persona hecho con [Godot 4.6](https://godotengine.org). Objetivo: Steam, para PC.
Esta versión es para un jugador y sirve para comprobar si lo básico divierte.

**Controles:** WASD moverse · E o clic (mantener) usar · Mayús correr · Esc pausa

## Abrirlo
En Godot 4.6: *Importar* → `project.godot` → F5.

## Cómo está montado
- `scripts/sim.gd`: reglas, precios y equilibrio. Todo cambio pasa por `act()`.
- `scripts/main.gd`: jugador, interacción y guardado.
- `scripts/garden.gd`, `scenery.gd`, `shapes.gd`: lo que se ve.
- `scripts/ui.gd`, `sounds.gd`: pantallas y sonido.

Las reglas están separadas de los gráficos para el multijugador con amigos de Steam:
el anfitrión ejecutará `Sim` y los demás le enviarán sus acciones. Aún no está hecho.

## Pruebas
```
godot --headless --path . --import
godot --headless --path . --script tests/test_sim.gd
xvfb-run godot --path . --fixed-fps 60 --script tests/play.gd -- /tmp
```

## Crear el .exe
```
mkdir -p build && godot --headless --path . --export-release Windows build/Limonada.exe
```
