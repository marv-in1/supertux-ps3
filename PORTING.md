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
> wurde für diese Dokumentation nicht zurückgesetzt. Etappe 2 portiert stattdessen
> den vom Nutzer ausdrücklich bestätigten aktuellen `master` mit SDL3; die
> tatsächlich gebauten SDL3-Bibliotheken und den Build-Stand sind weiter unten
> dokumentiert.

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

## Etappe 2 – Cross-Compile auf dem aktuellen SDL3-master

Für Etappe 2 wurde der ausdrücklich bestätigte aktuelle `origin/master`
verwendet, nicht der SDL2-Tag. Die folgende Tabelle beschreibt den tatsächlich
gebauten PPU-Stand; die statischen Bibliotheken liegen in dem Podman-Volume
`supertux-ps3-portlibs` unter `/usr/local/ps3dev/portlibs/ppu`.

| Bibliothek | PS3-/PPU-Status | Anmerkung |
|---|---|---|
| PhysFS 3 | statisch cross-kompiliert | POSIX/pthread-emb-Patch in `ps3/patches/physfs-pthread-emb.patch` |
| fmt | statisch cross-kompiliert | Revision in `ps3/build-portlibs.sh` gepinnt |
| GLM | Header/CMake-Paket installiert | keine Binary-Bibliothek nötig |
| FreeType 2.15.0 | statisch cross-kompiliert | Zlib, Bzip2, PNG, HarfBuzz, Brotli und HVF deaktiviert |
| SDL3 3.5.3 | statisch cross-kompiliert | Dummy-Video/Audio/Joystick für den ersten Link-Test; generischer PS3-Patch |
| SDL3_image 3.5.0 | statisch cross-kompiliert | stb_image statt des alten Container-libpng; PNG/JPEG über stb |
| SDL3_ttf 3.3.0 | statisch cross-kompiliert | HarfBuzz und PlutoSVG deaktiviert |
| OpenAL/Ogg/Vorbis | zunächst ersetzt | No-op-OpenAL- und Sound-File-Stubs; kein echtes Audio-Backend |
| OpenGL/RSXGL | zunächst deaktiviert | Null-Renderer für den Kompilier-/Link-Test; siehe Renderer-Plan |
| Netzwerk/Discord | deaktiviert | `ENABLE_NETWORKING=OFF`, `ENABLE_DISCORD=OFF` |

### Plattform-Anpassungen

- `cmake/ps3-toolchain.cmake` und `setup-toolchain.sh` richten die PPU-Toolchain
  ein; `ps3/build-portlibs.sh` baut die oben genannten Abhängigkeiten mit
  gepinnten Revisionen.
- `SUPERTUX_PS3` kapselt die ersten Plattform-Stubs. Dateisystem-URLs/Editor,
  Gamepad-Ereignisse und Rumble sind für diesen ersten Build keine aktiven
  PS3-Backends; der Null-Renderer wird vorläufig erzwungen.
- Der PS3-Standard-Datenpfad ist `/app_home/data`, der Schreibpfad
  `/dev_hdd0/tmp/supertux2`; beide lassen sich über
  `SUPERTUX2_DATA_DIR`/`SUPERTUX2_USER_DIR` überschreiben.
- Die PPU-newlib benötigt GNU-C/C++-Dialekte sowie die in
  `src/ps3/include/ps3_newlib_compat.h` dokumentierten C99-Kompatibilitäts-
  definitionen. Dadurch sind die zuvor aufgetretenen Fehler zu `std::stoi`,
  `vsnprintf`, `std::round` und `std::log2` behoben.
- `ps3/patches/` enthält die beiden nötigen Quelltext-Patches; die Revisionen
  sind in `ps3/build-portlibs.sh` gepinnt.

### Build-Status

Die CMake-Konfiguration und der vollständige Kompilier-/Link-Lauf für
`powerpc64-ps3-elf` sind erfolgreich. Das Ergebnis `build-ps3/supertux2` ist ein
statisch gelinktes, Big-Endian-PowerPC64-ELF (172 MB mit Debug-Informationen).
Dies ist ein headless Kompilier-/Link-Test mit Stubs, **kein auf der Konsole
getesteter Spiel-Port**. Das später erzeugte PKG wurde strukturell geprüft, aber
nicht auf einer Konsole installiert.

Die Linker-Analyse führte zu folgenden konkreten Anpassungen:

- SDL3s statisches Paket exportierte `-lpthread` als Link-Option ohne
  Portlib-Suchpfad. Der PS3-Block verwendet stattdessen die konkrete
  `libpthread.a` aus `${PS3DEV}/portlibs/ppu/lib`.
- Die neue newlib stellt mehrere deklarierte POSIX-Funktionen nicht bereit.
  `src/ps3/ps3_stubs.cpp` enthält kontrollierte Fallbacks für stdio-Locking,
  PhysFS-Benutzerverzeichnis, `sysconf`/`pathconf`, Dateispezialfunktionen,
  `pthread_sigmask` und SDL-Timer. Nicht verfügbare Symlink-Funktionen melden
  `ENOSYS`; Timer verwenden `gettimeofday`.
- Der SDL3-Patch deaktiviert iconv, weil die Toolchain zwar Deklarationen,
  aber keine Implementierung mitliefert; SDL verwendet seinen portablen
  Encoding-Fallback.
- OpenGL/RSXGL, echtes Audio, Netzwerk, Discord und eine native PS3-Eingabe-
  beziehungsweise OS-Integration sind in diesem Etappenergebnis weiterhin
  nicht implementiert. Der erzwungene Null-Renderer ist nur für diesen Test.

Ein separater nativer CMake-Konfigurationsversuch wurde wegen fehlender
Host-PhysFS-Installation auf dem PC nicht abgeschlossen; er ist kein Hinweis
auf einen Fehler im PS3-Build.

## Etappe 4 – PKG-Build

`build-pkg.sh` führt den PSL1GHT-Paketweg aus: CMake-Build (oder
`--skip-build`), Strippen, `sprxlinker`, `make_self_npdrm`, SFO-Erzeugung,
optionales Kopieren von `data/`, PKG-Erzeugung und Listen-Prüfung. Bevorzugt
werden die C-Werkzeuge aus `PSL1GHT/tools/sfo_pkg`; sie können mit
`PSL1GHT_SRC` oder `PKG_TOOL_DIR` angegeben werden. Der Aufruf erfolgt in der
PS3-Toolchain-Umgebung, beispielsweise im Container mit Repository unter
`/build` und Portlibs-Volume unter `/usr/local/ps3dev/portlibs/ppu`:

```bash
./build-pkg.sh                 # Build + vollständige Spieldaten
./build-pkg.sh --skip-build   # vorhandenen PPU-Build wieder verpacken
./build-pkg.sh --without-data # nur struktureller Smoke-Test, nicht spielbar
```

Das vollständige NPDRM-Paket `build-ps3/supertux-ps3.pkg` wurde mit etwa 318 MB
und 5.450 Einträgen erzeugt. Die C-List-Prüfung und das Extrahieren von
`USRDIR/EBOOT.BIN`, `PARAM.SFO`, `ICON0.PNG` sowie Spieldaten waren erfolgreich.
`package_finalize` erzeugt zusätzlich `supertux-ps3.gnpdrm.pkg`; dessen
Overwrite-Flag (`0x80000001`) wird von dem C-List-Werkzeug nicht akzeptiert.
Die Verifikation bezieht sich daher auf das ursprüngliche NPDRM-Paket.

**Keine Konsolen-Installation wurde durchgeführt.** Auch das vollständige
Paket enthält derzeit den headless Null-Renderer und Stub-Audio; es ist deshalb
kein fertiger, spielbarer SuperTux-Port. Der Smoke-Test ohne `data/` ist aus
denselben Gründen nicht spielbar.

## RSXGL-Integration (aktueller Arbeitsschritt)

- RSXGL wird als separates Projekt in Revision `835ecd3b39b0fc96bd09a31b5fe1e93c090bf5f3`
  mit dem in `ps3/build-rsxgl.sh` dokumentierten Prozess gebaut. Die statischen
  PPU-Bibliotheken `libGL.a` und `libEGL.a` sowie die Header liegen im
  Portlibs-Volume. Ein Minimalprogramm
  wurde bereits mit `powerpc64-ps3-elf-g++` cross-kompiliert und gelinkt.
- `SUPERTUX_PS3_RSXGL` aktiviert die native EGL-Anbindung nur, wenn Header und
  Bibliotheken gefunden werden. Andernfalls bleibt der headless Build erhalten.
- Der Renderer verwendet für PS3 `shader130.vert`/`shader130.frag`, GLSL 130,
  `attribute`/`varying`, `texture2D` und `mat4`-Uniforms. RSXGLs `mat3`-Uniform-
  Eintrag ist im gepinnten Stand ein No-op und wird daher nicht verwendet.
- EGL, NPOT-Texturen, FBO, Textur-Kopieren und VAO werden beim Kontextstart
  geprüft. FBO-Fehler führen zum vorhandenen Textur-Kopierpfad; fehlende VAOs
  zum VBO-/Attributpfad. Wenn weder FBO noch Kopieren funktioniert, wird der
  Null-Renderer verwendet. Blur ist auf einem einzelnen, günstigen Tap reduziert.
- Screenshots und Pixel-Picking sind bei dieser RSXGL-Revision deaktiviert,
  weil deren `glReadPixels`-Implementierung keine Pixel kopiert.
- Der separate Build `build-ps3-rsxgl/supertux2` wurde vollständig kompiliert
  und gelinkt: statisches Big-Endian-PowerPC64-ELF mit Debug-Informationen
  (etwa 181 MB). Auch `ps3/rsxgl_probe.cpp` wurde als PPU-Probe cross-kompiliert
  und gelinkt (etwa 18 MB). Dies belegt Build- und Link-Fähigkeit, nicht die
  Laufzeit auf der RSX.
- Der Headless-Fallback `build-ps3` wurde mit `SUPERTUX_PS3_RSXGL=OFF` ebenfalls
  vollständig neu kompiliert und gelinkt.
- Das vollständige RSXGL-Paket `build-ps3-rsxgl/supertux-ps3.pkg` (etwa 320 MB,
  5.452 Einträge) wurde erstellt und nach der Renderer-Härtung neu erzeugt.
  C-Listen- und Extraktionsprüfung waren für `USRDIR/EBOOT.BIN`, `PARAM.SFO`,
  `ICON0.PNG` und beide `shader130`-Dateien erfolgreich. Die entpackte
  `EBOOT.BIN` ist byteidentisch mit der signierten Paket-Staging-Datei.
  `package_finalize` erzeugte zusätzlich die `.gnpdrm.pkg`-Kopie; diese Kopie
  wurde nicht unabhängig gelistet oder installativ verifiziert.
- **Ein Konsolenstart, eine Installation oder eine spielbare Rendering-Ausgabe
  wurde noch nicht nachgewiesen.** Der Paketaufruf für diesen Build lautet
  `BUILD_DIR=build-ps3-rsxgl ./build-pkg.sh --skip-build` in der PSL1GHT-Umgebung.

## Renderer-Härtung nach Referenzabgleich

Nach der Auswertung von `extreme_tux_racer_ps3` wurden drei PS3-Renderer-
Punkte korrigiert: der NPOT-Probepuffer umfasst nun alle 60 Bytes der 3×5-
RGBA-Textur, Texturen mit fester Farbe werden auf der Big-endian-PPU als
explizite RGBA-Bytes hochgeladen und der Textur-Kopier-Fallback ist an
`GLContext::supports_copy()` gekoppelt. Ist weder ein vollständiger FBO noch
ein unterstützter Copy vorhanden, wird ein kontrollierter Fehler statt eines
ungültigen GL-Aufrufs erzeugt. Desktop-Packung und Desktop-Copy-Verhalten
bleiben unverändert.

Der RSXGL-Build `build-ps3-rsxgl` und der Headless-Build `build-ps3` wurden
nach diesen Änderungen vollständig kompiliert und gelinkt (jeweils Exit-Code
0). Ein Konsolenstart und eine visuelle RSXGL-Verifikation wurden weiterhin
nicht durchgeführt.

## Quellen

- [SuperTux v0.7.0.1 – INSTALL.md](https://github.com/SuperTux/supertux/blob/v0.7.0.1/INSTALL.md)
- [SuperTux v0.7.0.1 – CMakeLists.txt](https://github.com/SuperTux/supertux/blob/v0.7.0.1/CMakeLists.txt)
- [SuperTux v0.7.0.1 – vcpkg.json](https://github.com/SuperTux/supertux/blob/v0.7.0.1/vcpkg.json)
- [PSL1GHT](https://github.com/ps3dev/PSL1GHT)
- [ps3libraries](https://github.com/ps3dev/ps3libraries)
- [SDL2_PSL1GHT_Libs](https://github.com/humbertodias/SDL2_PSL1GHT_Libs)
- [RSXGL](https://github.com/gzorin/RSXGL)
