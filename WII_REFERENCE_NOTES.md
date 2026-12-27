# Referenzanalyse: SuperTux-Wii

## Zweck und Referenzstand

Diese Datei ergänzt `REFERENCE_NOTES.md` (ETR/PS3) um die zweite Referenz
`https://github.com/DeltaResero/SuperTux-Wii`. Sie dient als Quelle für
plattformspezifische Portierungsmuster, nicht als direkt kopierbarer Code.

- Lokaler Klon: `/home/marv/Downloads/SuperTux-Wii`
- Analysierter Stand: `main`, Commit
  `af154d27a922d0718f9c28d2e49d4a267c1df831`, Tag `v0.1.4-wii-d.08`
- Der README bezeichnet das Projekt als SuperTux Classic (Milestone 1),
  Version `0.1.4-wii-d.08`. Der aktuelle Quelltext enthält dennoch viele
  neuere Modernisierungen und Performance-Änderungen. Deshalb werden nur
  nachweisbare Muster übernommen, kein 1:1-Code aus der alten Spielversion.
- Die Analyse ist statisch. Es wurde kein Wii-Build, kein Konsolenstart und
  keine Laufzeitmessung durchgeführt. Aussagen über Hardwareverhalten sind
  entsprechend als prüfungsbedürftig gekennzeichnet.

## Kurzfazit und Abgleich mit unserem Stand

| Bereich | Wii-Referenz | Unser PS3-Stand | Konsequenz |
|---|---|---|---|
| Build/SDL/PPC | devkitPPC, statische Portlibs, CMake-Toolchain, SDL2, ELF→DOL | CMake, `powerpc64-ps3-elf`, PSL1GHT, statische PPU-Portlibs, SPRX/PKG | Toolchain-Validierung und statische Trennung als Checkliste nutzen; Wii-Flags, Bibliotheken und DOL-Packaging nicht übernehmen. |
| Renderer | SDL2/OpenGL über OpenGX, fixed-function, optionaler SDL-Renderer | RSXGL/EGL, GLSL 130, VBO/Attribute, FBO-/Copy-Fallbacks | Abstraktion und reduzierte Pfade sind hilfreich; OpenGX-, Client-Array- und `GL_QUADS`-Code nicht direkt übertragen. |
| Texturen | 4-Pixel-Ausrichtung auf Wii, Big-endian-Masken, Edge Smearing, teilweise RGB565 | RSXGL-Capability-Proben und explizite Big-endian-RGBA-Bytes | Byte-Reihenfolge und Alignment prüfen; Formate/NPOT nur nach RSXGL-Probe verwenden. |
| Input | native WPAD/PAD-Polling und synthetische SDL-Ereignisse | SDL3 mit PS3-Stubs; ETR enthält den besseren DualShock-3-Ansatz | Wii-APIs nicht kopieren; ETR-`ioPad`-Cache/Event-/XMB-Muster bleiben primäre Referenz. |
| RAM | keine vollständige numerische Budget-Dokumentation; mehrere konkrete Sparmaßnahmen | 256 MB XDR + 256 MB GDDR3, noch keine vollständige Laufzeitbilanz | XDR und GDDR3 getrennt bilanzieren; CPU-/GPU-Kopien, Framebuffer, Audio und Stacks einrechnen. |
| Assets | 719 Einzeldateien, etwa 17 MB `data/`, direkte Datei-I/O, keine Pack-Archiv-VFS | PhysFS, `USRDIR/data`, separates Benutzerverzeichnis; Pack/Streaming ist noch ein Pflichtschritt | Wii-Lade-/Packaging-Modell ausdrücklich nicht übernehmen; PhysFS beibehalten und gepackte/streamte Assets einführen. |
| Audio | SDL2_mixer mit Codecs und festen 32 Kanälen | derzeit OpenAL-/Decoder-Stubs | Kanalkonzept als Budget-Hinweis; echte Audioarchitektur weiterhin nach ETR/libaudio planen. |

## 1. Build-System, SDL und PowerPC

### Wii-Implementierung

`cmake/toolchains/Wii.cmake` setzt `CMAKE_SYSTEM_NAME=NintendoWii` und
`CMAKE_SYSTEM_PROCESSOR=powerpc`. Der Compiler ist `powerpc-eabi-gcc/g++` aus
devkitPPC. Die Flags enthalten unter anderem:

```text
-mrvl -mcpu=750 -meabi -mhard-float
-D__WII__ -DGEKKO
-ffunction-sections -fdata-sections
```

Die Toolchain trennt `libogc`, `portlibs/wii` und `portlibs/ppc`, erzwingt
statische Bibliotheken und verwendet Wii-spezifische pkg-config-Werkzeuge.
`CMakeLists.txt` prüft `DEVKITPRO`, `libogc` und `elf2dol`, definiert
`__WII__`/`GEKKO` und linkt je nach Konfiguration SDL2, SDL2_image,
SDL2_mixer, libogc sowie optional OpenGX/GLU/glut. Der Post-Build-Schritt
wandelt das ELF mit `elf2dol` in `boot.dol` um. Assets, Icon und `meta.xml`
werden laut README manuell neben das DOL kopiert.

Die SDL-Initialisierung ist inkrementell:

```text
main
  -> st_directory_setup() und Config
  -> st_audio_setup()       (SDL_INIT_AUDIO + Mix_OpenAudio)
  -> st_video_setup()       (SDL_INIT_VIDEO + Window/Renderer/GL)
  -> st_joystick_setup()    (SDL_INIT_JOYSTICK)
```

Relevante Stellen: `src/supertux.cpp`, `src/setup.cpp`, `src/video.cpp`,
`src/sound.cpp` und `cmake/toolchains/Wii.cmake`.

### Übertragbar versus Wii-spezifisch

Übernommen werden als Entwurfsprinzipien:

- eine eigene CMake-Toolchain-/Platform-Datei mit früher Umgebungs- und
  Bibliotheksprüfung;
- statische Portlibs und eine klare Trennung von Plattform-Backends;
- Big-endian-Behandlung über die tatsächlich verwendeten SDL-Pixelformate;
- Section-GC, Map-Dateien und Stripping nur, wenn PSL1GHT-Binutils und Linker
  diese Optionen nachweisbar unterstützen.

Nicht übernommen werden `powerpc-eabi-*`, `-mcpu=750`, `-mrvl`, `-meabi`,
libogc/OpenGX, WPAD/PAD, FAT/USB-Pfade, `elf2dol` oder das DOL-Layout. Für uns
bleiben `powerpc64-ps3-elf`, PSL1GHT und der SPRX/NPDRM/PKG-Weg maßgeblich.
Der Wii-Code verwendet außerdem C++23, `std::filesystem` und neuere SDL2-APIs;
diese sind keine Voraussetzung für unseren bestehenden PS3-Build.

## 2. Renderer und OpenGX

### Wii-Aufbau

Der Wii-Renderer wählt über `SurfaceData::create()` zwischen
`SurfaceOpenGL` und `SurfaceSDL` (`src/texture.cpp`). Der OpenGL-Pfad nutzt
`SDL_GL_CreateContext`, Matrix-Stacks, Client-side Vertex Arrays und
`glDrawArrays(GL_QUADS)`; Welt und Text besitzen separate Batch-/Cache-Pfade.
Es gibt dort keinen Shader-, FBO-, VBO- oder VAO-Pfad. Die Präsentation erfolgt
über `SDL_GL_SwapWindow`; der SDL-Pfad verwendet stattdessen SDL-Renderer-
Texturen oder direkte Blits. OpenGX ist die verlinkte SDL/OpenGL-Backend-
schicht, keine separate Renderer-Klasse im Spielcode.

### Was wir daraus übernehmen

- Die Idee einer Backend-Abstraktion mit einem reduzierten Fallbackpfad.
- Geordnete Batching-/Texture-Span-Listen als Konzept für weniger State-
  Wechsel; bei uns müssen daraus VBO-/Attribut-Aufrufe für RSXGL werden.
- Edge Smearing und explizite Textur-State-Tracks als Hinweise für saubere
  Texture-Uploads und Filterung.
- Die Erkenntnis, dass ein Build-Option/OpenGL-Schalter nicht automatisch
  einen funktionierenden Laufzeit-Fallback bedeutet. Fehler und Capabilities
  müssen geprüft werden.

### Was nicht kopiert wird

OpenGX-spezifische Texture-Lifetime- und Depth-after-Swap-Workarounds,
4-Pixel-Ausrichtung, der RGB565-Enum-Pfad, `GL_UNPACK_ROW_LENGTH`,
Client Arrays, `GL_QUADS`, fixed-function Matrix-Stacks sowie Wii-
Overscan-/Framebuffer-Sonderfälle sind nicht ohne eigene RSXGL-Probe
übernehmbar. Unser RSXGL-Pfad bleibt GLSL 130/VBO/Attribute mit EGL; ein
zusätzlicher direkter RSX-Flip darf nicht neben `eglSwapBuffers` eingeführt
werden.

## 3. Texturen, Endianness und RAM

### Konkrete Wii-Beobachtungen

- `src/video.cpp` allokiert immer eine 640×480-32-Bit-Kompatibilitäts-
  `screen`-Surface: etwa **1.228.800 Bytes (1,17 MiB)**. Ein optionaler
  SDL-Frame-Target kann eine weitere Fullscreen-Kopie sein.
- `src/texture.cpp` behält die ursprüngliche CPU-`SDL_Surface` und erzeugt
  zusätzlich eine Backend-Textur. Bei OpenGL entsteht während des Uploads
  kurzzeitig eine zweite, aufgestockte Surface. CPU- und GPU-Speicher sind
  daher nicht dasselbe Budget.
- Auf Wii werden Texturbreiten/-höhen auf Vielfache von 4 gerundet statt auf
  Potenz-von-zwei-Werte. Das kann Padding sparen, muss aber mit RSXGLs
  NPOT-/Filterverhalten verifiziert werden.
- Der Quelltext enthält einen 16-Bit-RGB565-Zweig für opake Texturen. Der
  normale GL-Ladepfad konvertiert jedoch zunächst zu RGBA8888; der Zweig ist
  dadurch nicht ohne Weiteres als tatsächlich genutzte Einsparung anzunehmen.
- `src/render_batcher.cpp` reserviert 4096 Vertices (etwa 64 KiB) und 64
  Spans und behält die Kapazität nach `clear()` bei. Das ist ein nützliches
  Batching-/Pooling-Muster, aber kein vollständiges Speicherbudget.
- Wiederholte Sprite-/Tile-Referenzen erzeugen in dieser Version mehrfach
  separate Surfaces; es gibt keine konsequente Bild-Deduplizierung oder
  Texture-Atlas-Bildung.
- `src/sound.cpp` nennt 32 Mixer-Kanäle und grob etwa 8 KiB für deren
  Mixer-Speicher. Das ist nur eine grobe Kanal-Schätzung, keine Gesamtbilanz.

### PS3-Budgetregeln

1. XDR und GDDR3 getrennt bilanzieren. CPU-Surfaces, Backend-Texturen,
   temporäre Upload-Kopien, Color/Depth/Double-Buffer, Audio, SDK und Thread-
   Stacks sind alle zu berücksichtigen; nominale 512 MB sind nicht alle für
   das Spiel verfügbar.
2. Vor dem Upload deduplizieren: gemeinsame Texturen/Atlas und opake 16-Bit-
   Formate nur nach tatsächlichem SDL-/RSXGL-Formatnachweis verwenden.
3. Vollbild-Kopien und unnötige Kompatibilitäts-Surfaces einsparen oder
   ausdrücklich budgetieren. Scene-spezifische Caches beim Wechsel freigeben.
4. Textur-, Text- und Level-Caches mit Byte-Limits statt nur Eintragzahlen
   begrenzen; CPU- und GPU-Kopien gemeinsam zählen.
5. Big-endian-Byte-Reihenfolge an expliziten `uint8_t`-Uploads und den
   RSXGL-Proben ausrichten, nicht an plattformabhängiger `uint32_t`-Packung.

## 4. Input

Die Wii-Version umgeht bei `__WII__` das normale SDL-Joystick-Öffnen und
pollt WPAD/PAD direkt. `st_poll_event()` injiziert daraus SDL-Joystick-
Ereignisse über eine kleine Warteschlange und speichert vorherige Hat-/Achsen-
Zustände (`src/setup.cpp`, `src/globals.cpp`). Das ist konzeptionell ähnlich
zu ETRs Cache-Prinzip, aber WPAD/PAD, Button-Mappings und Nunchuk-/Classic-
Controller-Logik sind Wii-spezifisch.

Für DualShock 3 bleibt daher die ETR-Referenz maßgeblich: `ioPadInit`,
`ioPadGetInfo2`/`ioPadGetData`, Cache bei `fresh.len == 0`, Edge-Erkennung,
64-Einträge-Eventqueue und `SYSUTIL_EXIT_GAME`. Die Wii-Implementierung dient
nur als zusätzliche Bestätigung, dass native Konsolen-Eingaben hinter der
SDL-Ereignisschicht kapselbar sind.

## 5. Assets, Dateisystem und Packaging

### Wii-Anti-Pattern

Der aktuelle Wii-Baum enthält **719 Dateien in `data/` mit etwa 17 MB**:
600 Bilddateien sowie Levels, Music und Sounds. Es wurde kein PhysFS-, Archiv-,
Pack- oder streamender Asset-Loader gefunden. `.strf`- und `.stgt`-Dateien
sind Text-Manifeste, die auf einzelne PNGs verweisen, keine gepackten Assets.
Bilder werden mit `IMG_Load`, Sounds mit `Mix_LoadWAV`, Music mit `Mix_LoadMUS`
und Text/Lisp-Dateien direkt mit `fopen`/`ifstream` gelesen.

Der Wii-Start legt `data/`, `config`, `save/` und `levels/` unter dem
Homebrew-Arbeitsverzeichnis an. Die README beschreibt das manuelle Kopieren
von `boot.dol` und dem rohen `data/`-Verzeichnis. Quelltextkommentare in
`src/globals.hpp` und `src/title.cpp` dokumentieren langsames Laden; eine
Laufzeitmessung liegt nicht vor. Hinzu kommen wiederholte Directory-Scans,
Dateiprüfungen und Neuladen von Sounds bei Szenenwechseln. Config-/Save-Schreiben
erfolgen direkt auf den Zielpfad und sind nicht atomar.

### Konsequenz für unseren Port

Diese Einzeldatei-Strategie wird **nicht** übernommen. Wir behalten PhysFS
und das PS3-Paketlayout und stellen das Asset-Packaging von Anfang an auf
gepackte/streamte Assets um:

- PhysFS als Leseabstraktion; ein Pack-Archiv/Index für kleine Assets und
  Streaming für große Musik-/Payload-Dateien;
- das Paketlayout `USRDIR/data` und den aus `argv[0]` abgeleiteten Mount;
- ein separates schreibbares Benutzerverzeichnis unter
  `/dev_hdd0/tmp/supertux2`.

Das bloße Kopieren von `data/` in das PKG ist dabei noch kein nachweisbares
Pack-Archiv. Die Umstellung auf ein Archiv/Index plus Streaming ist deshalb
als nächster Asset-Schritt ausdrücklich zu planen und zu verifizieren.

Schreibzugriffe auf Config/Saves sollten mittelfristig per temporärer Datei
und Rename atomar werden. Das ist eine Verbesserung, keine übernommene Wii-
Funktion.

## 6. Konkrete Übernahme für die nächsten PS3-Schritte

1. **Zuerst Konsolenstart verifizieren:** Das aktuelle diagnostische
   `SUPERTUXD`-PKG mit `RESOLUTION=55` und `SOUND_FORMAT=1` muss auf dem
   CECH-L04 installiert und beobachtet werden. Ein erfolgreicher Cross-Build
   oder eine Paketliste ist kein Startnachweis.
2. **Renderer:** RSXGL/EGL und Capability-Fallbacks beibehalten. Batching-
   Prinzip und Textur-Hygiene aus Wii als Ideen nutzen; keine OpenGX-/
   Fixed-Function-Implementierung kopieren.
3. **Speicher:** ein richtiges XDR-/GDDR3-Budget mit CPU-/GPU-Kopien,
   Framebuffern, Audio und Stacks erstellen; Texture-Deduplizierung und
   Scene-Cache-Limits priorisieren.
4. **Assets:** PhysFS beibehalten und gepackte/streamte Assets von Anfang an
   einführen, nicht auf Wii-Einzeldatei-Laden zurückfallen. `USRDIR/data`
   und das separate Benutzerverzeichnis beibehalten.
5. **Input/Audio:** ETR bleibt die primäre PS3-Referenz für DualShock und
   libaudio. Wii-Mixer-Kanäle nur als Budget-Hinweis verwenden.
6. **Build:** CMake- und Pinning-Ansatz beibehalten; Wii-Toolchain nur als
   Checkliste für frühzeitige Abhängigkeits-/Plattformprüfungen nutzen.

## Quellen und Prüfgrenzen

- `README.md`, `CMakeLists.txt`, `cmake/toolchains/Wii.cmake`,
  `cmake/Platform/NintendoWii.cmake`
- `src/supertux.cpp`, `src/setup.cpp`, `src/video.cpp`, `src/texture.cpp`,
  `src/render_batcher.cpp`, `src/globals.cpp`, `src/filesystem.cpp`,
  `src/sound.cpp`, `src/lispreader.cpp`, `src/title.cpp`, `src/worldmap.cpp`
- `data/`-Bestandsaufnahme und Manifeste `.strf`/`.stgt`/`.stwt`
- Referenzrepository: <https://github.com/DeltaResero/SuperTux-Wii>

Keine dieser statischen Beobachtungen beweist ein funktionierendes Wii-
oder PS3-Laufzeitverhalten. Insbesondere bleiben RSXGL-NPOT, Texturformate,
FBO/Copy, DualShock-Eingabe, Audio und der Konsolenstart separate Tests
beziehungsweise Verifizierungsziele.
