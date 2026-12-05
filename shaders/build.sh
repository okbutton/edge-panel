#!/bin/sh
# Compiles each .frag here to a .qsb that Qt Quick loads, for every graphics API it might
# use (Vulkan, OpenGL, GLES). Run after editing a shader; the panel reloads by itself.
# qsb has no #include, so common.glsl is pasted in first.
set -e
cd "$(dirname "$(readlink -f "$0")")"
qsb=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for f in *.frag; do
  awk '/^#include "common.glsl"/ { while ((getline line < "common.glsl") > 0) print line; next } { print }' "$f" > "$tmp/$f"
  "$qsb" --qt6 -o "$f.qsb" "$tmp/$f"
  echo "built $f.qsb"
done
