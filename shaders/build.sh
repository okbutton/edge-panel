#!/bin/sh
# Compiles each .frag here to a .qsb that Qt Quick loads, for every graphics API it might
# use (Vulkan, OpenGL, GLES). Run after editing a shader; the panel reloads by itself.
set -e
cd "$(dirname "$(readlink -f "$0")")"
qsb=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
for f in *.frag; do
  "$qsb" --qt6 -o "$f.qsb" "$f"
  echo "built $f.qsb"
done
