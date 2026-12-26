#!/bin/bash
# Saca una captura del juego sin pantalla.  Uso:  herramientas/captura.sh QUE:SEGUNDOS:archivo.png
#   QUE = carga | jugar | ficha | coleccion | ligas | amigos | tienda | final
#       | pies[@puerta][#segundo]  |  dedos[@puerta][#segundo]
#   ej.: herramientas/captura.sh "dedos@3#52.0:3.0:/tmp/mar.png"
# Necesita Godot 4.8 en $GODOT (o en /home/claude/godot) y xvfb-run.
cd "$(dirname "$0")/.."
G=${GODOT:-/home/claude/godot/Godot_v4.8-stable_linux.x86_64}
timeout 150 xvfb-run -a -s "-screen 0 720x1560x24" "$G" --path . --audio-driver Dummy \
  --rendering-driver opengl3 --resolution 720x1560 -- --captura="$1" 2>&1 | grep -E "SCRIPT|Parse" | head -3
