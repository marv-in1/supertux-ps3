# PS3-Portierung: Abhängigkeitsanalyse

## Referenz und Ziel

Diese Analyse bezieht sich auf **SuperTux v0.7.0.1** (Tag `v0.7.0.1`, Commit
`a4365f9ba2fd2b5f5030eb3a1e0195c5db0bf56d`). Grundlage sind die Dateien
`INSTALL.md`, `CMakeLists.txt`, `vcpkg.json` und `.gitmodules` dieses Tags.

Ziel ist ein natives Homebrew für die PPU des Cell-Prozessors mit der
PSL1GHT-Toolchain (`powerpc64-ps3-elf`) unter GameOS.

> **Versionshinweis:** Der bei der Analyse geklonte `origin/master`
> (`372379e60`) ist bereits ein späterer Stand mit SDL3. Die folgende Tabelle
> beschreibt bewusst den angeforderten SDL2-Stand `v0.7.0.1`. Der Code-Branch
> wurde für diese Dokumentation nicht zurückgesetzt.

## Abhängigkeiten

| Library | Im PSL1GHT/PS3-Ökosystem vorhanden? | Aufwand | Quelle / Anmerkung |
|---|---|---:|---|
| **SDL2** | Ja, als separater Port | Mittel | [ps3libraries, Script 014](https://github.com/ps3dev/ps3libraries/blob/master/scripts/014-sdl2_psl1ght.sh); [SDL2_PSL1GHT](https://github.com/sergiou87/SDL2_PSL1GHT). Patches und SDL-Version prüfen. |
| **SDL2_image** | Ja, externer Port | Mittel | [SDL2_PSL1GHT_Libs](https://github.com/humbertodias/SDL2_PSL1GHT_Libs), Script für 2.8.2; PNG/JPEG vorhanden, TIFF/WebP im untersuchten Skript deaktiviert. |
| **SDL2_ttf** | Ja, externer Port bzw. mitgeliefertes Submodule | Mittel | [SDL2_PSL1GHT_Libs](https://github.com/humbertodias/SDL2_PSL1GHT_Libs), 2.22.0; FreeType nötig, HarfBuzz dort deaktiviert. |
| **OpenAL Soft** | Kein etablierter PSL1GHT-Port gefunden | Hoch | Pflichtabhängigkeit in [CMakeLists.txt](https://github.com/SuperTux/supertux/blob/v0.7.0.1/CMakeLists.txt); Audio-Backend oder Stub nötig. |
| **PhysFS** | Kein etablierter PSL1GHT-Port gefunden | Mittel–hoch | Ebenfalls Pflichtabhängigkeit; für `powerpc64-ps3-elf` selbst übersetzen und PS3-Pfade anpassen. |
| **GLM** | Header-only, kein Binary-Port nötig | Niedrig | Header und CMake-Paket aus upstream übernehmbar. |
| **fmt** | Kein spezifischer PS3-Port gefunden | Mittel | Selbst statisch cross-kompilieren oder header-only verwenden. |
| **FreeType** | Ja über `ps3libraries` | Niedrig–mittel | [Script 004](https://github.com/ps3dev/ps3libraries/blob/master/scripts/004-freetype-2.4.3.sh); ältere Version, aktuelle Version gegebenenfalls patchen. |
| **libpng + zlib** | Ja über `ps3libraries` | Niedrig–mittel | [libpng Script 002](https://github.com/ps3dev/ps3libraries/blob/master/scripts/002-libpng-1.4.4.sh), [zlib Script 001](https://github.com/ps3dev/ps3libraries/blob/master/scripts/001-zlib-1.2.13.sh). |
| **Ogg + Vorbis/VorbisFile** | Ja über `ps3libraries` | Niedrig–mittel | [Ogg Script 007](https://github.com/ps3dev/ps3libraries/blob/master/scripts/007-libogg-1.3.4.sh), [Vorbis Script 008](https://github.com/ps3dev/ps3libraries/blob/master/scripts/008-libvorbis-1.3.5.sh). |
| **libcurl** | Ja über `ps3libraries`, aber optional | Niedrig, wenn deaktiviert | [Script 028](https://github.com/ps3dev/ps3libraries/blob/master/scripts/028-libcurl-7.64.1.sh). Für das PS3-Ziel `ENABLE_NETWORKING=OFF` setzen. |
| **RAQM / HarfBuzz / FriBidi** | Kein etablierter PS3-Port gefunden | Niedrig, wenn deaktiviert | Optional für bidirektionale Texte; für den ersten Port deaktivieren und die Einschränkung dokumentieren. |
| **OpenGL / GLEW / libepoxy / RSXGL** | RSXGL ist **separat**, nicht im aktuellen PSL1GHT-Kern enthalten | Hoch | [RSXGL](https://github.com/gzorin/RSXGL); GL-Loader und Renderer müssen angepasst werden. |
| **Squirrel / simpleSquirrel** | Mitgeliefertes Submodule | Niedrig–mittel | Kein separates PS3-Port nötig; C++17/PPC-Kompatibilität prüfen. |
| **tinygettext, sexp-cpp, SDL_SavePNG, partio_zip, findlocale, obstack** | Im Repository bzw. als Submodules vorhanden | Niedrig | Direkt mit cross-kompilieren; keine externen PS3-Ports erforderlich. |
| **Boost** | In `v0.7.0.1` nicht als Abhängigkeit eingebunden | Entfällt | Weder in `CMakeLists.txt` noch in `vcpkg.json` des Tags gefunden. |
| **Discord SDK** | Optional | Entfällt | Für PS3 deaktivieren. |

## Einordnung für den ersten Build

- **Netzwerk und Discord deaktivieren:** `ENABLE_NETWORKING=OFF` und
  `ENABLE_DISCORD=OFF`. Dadurch entfällt libcurl für das initiale Ziel; der
  Nutzer benötigte keinen Netzwerkzugriff der Konsole.
- **OpenGL zunächst separat behandeln:** Der SDL-Renderer kann als
  Kompilier-/Funktionsreferenz dienen. Für die RSX-Beschleunigung ist RSXGL
  getrennt von PSL1GHT zu bauen und in die Renderer-Abstraktion einzubinden.
- **OpenAL und PhysFS sind die großen nicht trivial verfügbaren
  Pflichtabhängigkeiten.** Sie benötigen entweder eigene PPU-Builds oder
  Plattform-Stubs bis zum vollständigen Port.
- **SDL2_ttf/RAQM:** Die vorhandenen SDL2_ttf-Build-Skripte deaktivieren
  HarfBuzz. Bidirektionale und komplexe Textdarstellung daher zunächst
  reduzieren oder gesondert portieren.
- **Mitgelieferte Komponenten:** Submodules mit
  `git submodule update --init --recursive` beschaffen; sie sind keine
  zusätzlichen externen PS3-Abhängigkeiten.

## Renderer-Hinweis

RSXGL ist ein separates Projekt und nicht einfach Bestandteil des aktuellen
PSL1GHT-Repositories. Die [RSXGL-STATUS-Datei](https://github.com/gzorin/RSXGL/blob/master/STATUS)
beschreibt eine OpenGL-3.1-Teilmenge mit GLSL-1.40-Unterstützung. Die pauschale
Annahme „nur OpenGL 2.x“ wird daher für Etappe 3 nicht übernommen; die tatsächlich
verwendete RSXGL-Version und ihre Fähigkeiten sind vor der Shader-Portierung zu
prüfen.

## Nächste Schritte

1. psl1ght-Toolchain und PPU-Portlibs einrichten (`setup-toolchain.sh`).
2. Submodules initialisieren und CMake mit dem PS3-Toolchain-File konfigurieren.
3. Fehler und fehlende Plattform-Stubs für Dateisystem, Audio, Input und OpenGL
   erfassen.
4. Textur- und Asset-Budget für 256 MB XDR-RAM und 256 MB GDDR3-VRAM festlegen.

## Quellen

- [SuperTux v0.7.0.1 – INSTALL.md](https://github.com/SuperTux/supertux/blob/v0.7.0.1/INSTALL.md)
- [SuperTux v0.7.0.1 – CMakeLists.txt](https://github.com/SuperTux/supertux/blob/v0.7.0.1/CMakeLists.txt)
- [SuperTux v0.7.0.1 – vcpkg.json](https://github.com/SuperTux/supertux/blob/v0.7.0.1/vcpkg.json)
- [PSL1GHT](https://github.com/ps3dev/PSL1GHT)
- [ps3libraries](https://github.com/ps3dev/ps3libraries)
- [SDL2_PSL1GHT_Libs](https://github.com/humbertodias/SDL2_PSL1GHT_Libs)
- [RSXGL](https://github.com/gzorin/RSXGL)
