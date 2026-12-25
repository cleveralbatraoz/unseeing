```sh
mkdir -p game/build/web && godot --headless --path game --export-release Web && python3 -m http.server 8743 -b 127.0.0.1 -d game/build/web
```
