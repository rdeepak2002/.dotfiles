#!/bin/bash
# Runs inside the container. Uses this computer's own Vulkan driver, mounted at
# /run/host/lib, because Fedora's may not know its kernel's GPU driver (aurora).
# Only the driver, and the libraries it needs that Fedora lacks, are borrowed.
libs=/run/gpu
manifests=()
for manifest in /run/host/icd.d/*.json; do
  driver="$(sed -n 's/.*"library_path": *"\([^"]*\)".*/\1/p' "$manifest")"
  driver="/run/host/lib/${driver##*/}"
  [ -e "$driver" ] || continue
  for _ in 1 2 3 4 5; do
    missing="$(LD_LIBRARY_PATH=$libs ldd "$driver" 2>/dev/null | awk '/not found/ {print $1}' | sort -u)"
    [ -n "$missing" ] || break
    for lib in $missing; do ln -sf "/run/host/lib/$lib" "$libs/$lib"; done
  done
  sed "s|\"library_path\": *\"[^\"]*\"|\"library_path\": \"$driver\"|" "$manifest" > "$libs/${manifest##*/}"
  manifests+=("$libs/${manifest##*/}")
done
if [ "${#manifests[@]}" -gt 0 ]; then
  export LD_LIBRARY_PATH="$libs"
  VK_DRIVER_FILES="$(IFS=:; echo "${manifests[*]}")"
  export VK_DRIVER_FILES
fi
exec "$@"
