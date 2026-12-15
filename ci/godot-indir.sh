#!/usr/bin/env bash
# Godot'yu (Linux, başsız çalışabilen sürüm) indirir ve "godot" komutu olarak kurar.
set -euo pipefail
: "${GODOT_RELEASE:=4.8-stable}"
url="https://github.com/godotengine/godot-builds/releases/download/${GODOT_RELEASE}/Godot_v${GODOT_RELEASE}_linux.x86_64.zip"
curl -fsSL -o /tmp/godot.zip "$url"
unzip -q -o /tmp/godot.zip -d /tmp/godot-bin
sudo install -m 0755 "/tmp/godot-bin/Godot_v${GODOT_RELEASE}_linux.x86_64" /usr/local/bin/godot
godot --headless --version
