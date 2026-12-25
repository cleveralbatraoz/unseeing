## Build & Run

```sh
./build-models.sh
cd game
godot --headless --script addons/audio/pack.gd
mkdir -p build/web
godot --headless --export-release Web
python3 -m http.server 8743 -b 127.0.0.1 -d build/web
```
