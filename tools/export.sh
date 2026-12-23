#!/usr/bin/env bash
# Exports the game and packs each system's build into a zip, plus their checksums: what the release
# workflow attaches, and what the export check builds on every pull request. The names carry no
# version, so https://github.com/itriumid/felterra-cardboard-brigade/releases/latest/download/<name>
# always means the newest release; the version is in the release itself and in the Windows and macOS
# builds' own metadata, all from config/version. Needs Godot's export templates, and a Mac for the
# macOS build, for its codesign; the others export from Linux too.
#
#   GODOT=/path/to/godot tools/export.sh [output folder] [windows|macos|linux|linux_arm ...]
#
# GODOT defaults to `godot` on the path, the output folder to build/release, and the systems to all
# of them.

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT:-godot}"
out="${1:-$here/build/release}"
if [ $# -gt 1 ]; then
  systems=("${@:2}")
else
  systems=(windows macos linux linux_arm)
fi
for system in "${systems[@]}"; do
  case "$system" in
    windows | linux | linux_arm) ;;
    macos)
      if ! command -v codesign > /dev/null; then
        echo "error: the macOS build needs a Mac, for its codesign" >&2
        exit 1
      fi
      ;;
    *)
      echo "error: there's no system called $system; use windows, macos, linux or linux_arm" >&2
      exit 1
      ;;
  esac
done
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$here/project.godot")
if [ -z "$version" ]; then
  echo "error: project.godot has no config/version" >&2
  exit 1
fi
name="FelterraCardboardBrigade"
title="Felterra Cardboard Brigade"
echo "Exporting version $version"

cd "$here"
for system in "${systems[@]}"; do
  rm -rf "build/$system"
  mkdir -p "build/$system"
done
mkdir -p "$out"
# As an absolute path: the zipping below happens from inside each system's folder, where a
# relative one would point nowhere.
out="$(cd "$out" && pwd)"
rm -f "$out/${name}"_*
"$godot" --headless --path . --import > build/import.log 2>&1 || { cat build/import.log; exit 1; }

# Exports one preset, and checks the file it should have made: Godot reports some failures in the
# log but still exits 0.
export_preset() {
  local preset="$1" file="$2"
  local log="build/export_${preset// /_}.log"
  echo "Exporting $preset"
  if ! "$godot" --headless --path . --export-release "$preset" > "$log" 2>&1 || [ ! -s "$file" ]; then
    cat "$log"
    echo "error: $file wasn't exported" >&2
    exit 1
  fi
}

# Every build carries our license and the typeface's.
licenses=(LICENSE game/fonts/plus_jakarta_sans_license.txt)

# Zips an exported file with the licenses, all at the top of the zip.
pack() {
  local file="$1" build="$2"
  zip -q -X -j "$out/${name}_$build.zip" "$file" "${licenses[@]}"
}

for system in "${systems[@]}"; do
  case "$system" in
    windows)
      export_preset "Windows" "build/windows/$title.exe"
      pack "build/windows/$title.exe" windows_x86_64
      ;;
    linux)
      export_preset "Linux" build/linux/felterra_cardboard_brigade.x86_64
      chmod +x build/linux/felterra_cardboard_brigade.x86_64
      pack build/linux/felterra_cardboard_brigade.x86_64 linux_x86_64
      ;;
    linux_arm)
      export_preset "Linux ARM" build/linux_arm/felterra_cardboard_brigade.arm64
      chmod +x build/linux_arm/felterra_cardboard_brigade.arm64
      pack build/linux_arm/felterra_cardboard_brigade.arm64 linux_arm64
      ;;
    macos)
      export_preset "macOS" "build/macos/$title.zip"
      # macOS can't have a colon in a file name, so the app is renamed to match the others. The
      # licenses go inside it, and it's signed again, ad hoc as Godot signed it, to cover them. The
      # zip carries no macOS file metadata, so every unzip tool, not only Finder, extracts it with
      # its seal intact.
      mkdir -p build/macos/app
      (cd build/macos/app && unzip -q "../$title.zip" && if [ ! -d "$title.app" ]; then mv ./*.app "$title.app"; fi)
      app="build/macos/app/$title.app"
      cp "${licenses[@]}" "$app/Contents/Resources/"
      codesign --force --deep --sign - "$app"
      codesign --verify --deep "$app"
      ditto -c -k --norsrc --noextattr --noacl --keepParent "$app" "$out/${name}_macos_universal.zip"
      ;;
  esac
done
(cd "$out" && shasum -a 256 "${name}"_*.zip > "${name}_checksums.txt")
ls -l "$out"
