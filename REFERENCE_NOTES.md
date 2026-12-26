# Referenzanalyse: extreme_tux_racer_ps3

## Zweck und Referenzstand

Diese Datei ist die dauerhafte Referenz für den PS3-Port von SuperTux. Sie
dient bei Cross-Compile-, Renderer-, Input-, Audio-, Dateisystem-, PKG- und
Konsolenproblemen als erster Blick, bevor eigene Lösungen entworfen werden.

- Referenzrepository: <https://github.com/tpolasek/extreme_tux_racer_ps3>
- Lokaler Klon: `/home/marv/Downloads/extreme_tux_racer_ps3`
- Analysierter Stand: `main`, Commit
  `10d96c76a712cd0233feafe9726b3c276660b97f` (`1.1.0`)
- Zielrepository: `marv-in1/supertux-ps3`, Branch `master`

Die Analyse umfasst den Hauptspiel-Build `src/Makefile.ps3`, die PS3-Backends
unter `src/ps3/`, die Packaging-Skripte und die zugehörigen Dokumentation-
und Demo-Dateien. Der separate Demo-Build `src/ps3/Makefile` wird nicht mit
dem Hauptspiel-Build verwechselt.

**Validierungsgrenze:** Die folgenden Aussagen beschreiben Quelltext und
vorhandene Build-Artefakte. Sie sind kein Nachweis eines Starts oder einer
spielbaren Laufzeit auf einer PS3. Insbesondere wurden keine PKG-Installation,
kein RSX-Rendering, keine Audioausgabe und keine DualShock-Eingabe auf echter
Hardware verifiziert. Die ETR-README enthält außerdem Stellen, die dem
aktuellen Quelltext widersprechen; diese werden unten ausdrücklich markiert.

## Kurzfazit

ETR löst mehrere plattformspezifische Grundprobleme sehr direkt und mit
guten Hardware-Hinweisen:

- ein natives PSL1GHT-DualShock-Backend mit Event-Caching und XMB-Quit;
- einen realen WAV-/Vorbis-libaudio-Backend (trotz veralteter README);
- explizite RSX-Ausrichtung, Double Buffering und Flush-/Idle-Disziplin;
- ein konsistentes `USRDIR/data`-Layout zwischen PKG und Laufzeitpfaden;
- ein kompletter Strip/SPRX/NPDRM/SFO/PKG-Ablauf und optionale Deployment-
  Skripte.

Der ETR-Renderer ist dagegen **kein direkt wiederverwendbarer Ersatz** für
unseren SuperTux-Renderer: Er emuliert fixed-function OpenGL direkt über
RSX-Befehle. SuperTux verwendet bereits einen GL3-Core-Painter mit VBO/
Attributen, GLSL 130 und RSXGL/EGL. Deshalb bleiben RSXGL und der bestehende
Renderer-Aufbau die Basis; aus ETR übernehmen wir vor allem deren
Hardware-Disziplin und die nicht grafischen Backends.

## 1. Build-System und Toolchain

### ETR

Der Hauptspiel-Build verwendet `src/Makefile.ps3` mit
`$(PSL1GHT)/psl1ght/ppu_rules`:

- Compiler-Flags: `-O2 -Wall -g -std=gnu++14 -mcpu=cell $(MACHDEP)`;
- die GNU-Dialekte sind bewusst gewählt, weil striktes `-std=c++14` bei
  PS3-newlib Deklarationen wie `snprintf`/`vsnprintf` verstecken kann;
- `n_window.cpp` und `n_audio.cpp` werden ersetzt durch explizite PS3-
  Backends;
- `ps3/include` steht in der Include-Reihenfolge an erster Stelle, damit
  `<GL/gl.h>` auf den ETR-Shim zeigt;
- extension-spezifische `vpath`-Regeln verhindern, dass native `src/*.o`
  versehentlich in den PPU-Link gelangen;
- Cg-Shader werden als `.vpo`/`.fpo` erzeugt und mit `bin2o` gelinkt;
- statische Bibliotheken sind abhängig-vor-Abhängigkeit angeordnet, unter
  anderem `vorbisfile -> vorbis -> ogg` und `png -> z`.

Wichtige Quelltextdetails und Dokumentationsfallen:

- `src/Makefile.ps3` deklariert `LIBDIRS`, verwendet für die tatsächlichen
  Include-/Library-Pfade aber `$(PORTLIBS)`. Ein Override von `LIBDIRS` allein
  wirkt daher nicht.
- Das frühere `OFILES`-Assignment wird später überschrieben; die effektive
  Liste steht bei den Shader-/Backend-Zuweisungen.
- Die README behauptet, das Build-Skript entferne veraltete `src/*.o`.
  Das aktuelle Skript und die Clean-Regel tun das nicht; die Schutzwirkung
  kommt von den endungsspezifischen `vpath`-Regeln.
- Die README nennt nur FreeType/PNG/zlib als Prerequisites, der aktuelle
  Build benötigt zusätzlich Vorbis/Ogg und libaudio.
- Die aktiven Spiel-Shader sind `etr3d`, `etr_terrain` und `etr_ui`.
  `etr2d.*`, `etr_vp.*` und `etr_fp.*` sind Legacy-/Demo-Dateien.

### Unser Stand

Wir verwenden CMake mit `cmake/ps3-toolchain.cmake`, statische PPU-Portlibs
und `powerpc64-ps3-elf-*`. Der RSXGL-Build wurde erfolgreich kompiliert und
gelinkt; das ist ein Build-Nachweis, kein Runtime-Nachweis.

Relevante Abweichungen:

| Gebiet | ETR | SuperTux aktuell | Bewertung |
|---|---|---|---|
| Build-System | Make + `ppu_rules` | CMake + Toolchain-File | CMake beibehalten; ETRs explizite Backend-Listen und Include-Reihenfolge als Modell nutzen. |
| Compiler-Dialekt | `-std=gnu++14`, `-mcpu=cell` | C++17/GNU-Flags, Compiler-Defaults | GNU-Dialekt und Cell-/ABI-Flags gezielt prüfen, nicht ungeprüft kopieren. |
| Portlibs | `PORTLIBS` wird tatsächlich verwendet | gepinnte Revisionen in `ps3/build-portlibs.sh` | Unser Pinning ist besser; ETRs ungenutzte `LIBDIRS`-Variable nicht übernehmen. |
| Source-Auswahl | explizite PS3-Backend-Liste | CMake-Glob mit Ausschlüssen | Explizite PS3-Dateilisten reduzieren das Risiko unbeabsichtigter Stubs. |
| Shader | Offline Cg + `bin2o` | Laufzeit-GLSL 130 über RSXGL | Für unseren RSXGL-Weg keine Cg-Umstellung vornehmen. |
| Link-Reihenfolge | dependent before dependency | bereits angepasst, unter anderem absolute `libpthread.a` | Bestehende funktionierende Reihenfolge beibehalten; bei neuen Audiobibliotheken neu prüfen. |

### Konkrete Übernahme

1. ETRs bewusste GNU-Newlib-Flags und die Erklärung dazu in unsere
   Toolchain-Dokumentation übernehmen.
2. Eine explizite Liste der PS3-spezifischen Quellen/Backends in CMake
   erwägen, damit zukünftige Stubs nicht automatisch und ungeprüft eingebunden
   werden.
3. Die ETR-Hinweise zu Include-Reihenfolge und statischer Link-Reihenfolge
   als Checkliste für neue Backends verwenden.
4. Keine ETR-`-mcpu=cell`- oder Shader-Regeln blind übernehmen, ohne den
   Unterschied zwischen `ppu-gcc` und `powerpc64-ps3-elf-gcc` sowie die
   tatsächlich generierten Compiler-Flags zu prüfen.

## 2. Renderer und RSX

### ETRs Ansatz

ETR verwendet `src/ps3/source/ps3_gl.cpp` als eigenen OpenGL-zu-RS X-Shim.
Er implementiert unter anderem:

- Matrix-Stacks, immediate mode und Client-side Arrays;
- Texturen, einfache Blend-/Depth-Zustände, Lighting/Fog und Textur-Koordinaten-
  erzeugung;
- direkte RSX-Befehlsübermittlung, Vertex-Ringe und Cg-Shader;
- `rsxutil.cpp` mit video configuration, linearen XRGB-/Z24S8-Surfaces,
  Double Buffering, VSync und Flip.

Der Shim ist ausdrücklich keine vollständige OpenGL-Implementierung. Unter
anderem sind FBO/Render-to-Texture, VBO/VAO, GLSL-API, Scissor, Cull-/Face-
Steuerung und funktionales `glReadPixels` nicht vorhanden. Mehrere Funktionen
sind Approximationen oder No-ops. `glReadPixels` ist ein leerer Stub; Screenshots
verwendet ETR stattdessen in einem separaten Demo-Pfad direkt aus der RSX-
Farboberfläche.

Die aktuelle ETR-README beschreibt den Stand als nur 2D und 3D als deferred.
Der aktuelle Quelltext enthält jedoch einen umfangreichen 3D-Pfad einschließlich
`gluPerspective`/`gluSphere` und aktivem Renn-Rendering. Auch diese README-Angabe
ist daher nicht als aktuelle Fähigkeitsliste zu verwenden.

### RSX-spezifische Erkenntnisse, die wir übernehmen können

- Surface-Offsets und Pitches auf 64 Byte Ausrichtung prüfen;
- Host-Puffer mit passender Alignment anfordern;
- vor dem Lesen von GPU-Schreiben eine RSX-Idle-/Label-Synchronisation
  durchführen;
- Flip-Reihenfolge: vorherigen Flip abwarten, aktuellen Framebuffer
  einreichen, togglen und neuen Render Target setzen;
- RSX-Zustand nach Framebuffer-Flips invalidieren, damit Cache und tatsächlich
  gesendeter Zustand nicht auseinanderlaufen;
- Textur-Upload mit expliziter Byte-Reihenfolge und Alignment statt
  plattformabhängiger `uint32_t`-Packung.

Diese Punkte sind für direkten RSX-Zugriff relevant. Sie werden **nicht**
gleichzeitig mit `eglSwapBuffers` und einem zweiten RSX-Flip-Pfad verwendet.

### Unser Ansatz und Abgleich

Unser aktueller Weg ist:

```text
GLPainter -> GL33CoreContext -> GLSL 130/VBO/Attribute -> RSXGL -> EGL
           -> eglSwapBuffers
```

Das ist für SuperTux die passende Basis. ETRs Matrix-Stacks, Immediate Mode,
Client Arrays, direkte Vertex-Ringe, Cg-Fragment-Patching und sein
Default-Framebuffer-only-Design werden nicht übernommen. Insbesondere darf
kein ETR-`rsxutil::flip()` zusätzlich zu RSXGLs `eglSwapBuffers()` laufen.

Der Abgleich hat zusätzlich konkrete Prüfpunkte in unserem Code geliefert:

| Prüfpunkt | Beobachtung im SuperTux-Quelltext | Empfohlene Behandlung |
|---|---|---|
| NPOT-Probe | `RsxglContext::probe_capabilities()` übergibt für eine 3×5-RGBA-Textur nur ein 4-Byte-Array | Puffer auf `3 * 5 * 4` Bytes korrigieren; Probe erneut ausführen. |
| Big-endian-Farbigtexturen | `Color::rgba()` packt numerisch ABGR und wird als `GL_RGBA`/`GL_UNSIGNED_BYTE` hochgeladen | Explizite `uint8_t[R,G,B,A]`-Bytes verwenden und auf PPU testen. |
| Copy-Fallback | `GLTextureRenderer::end_draw()` kopiert, wenn kein FBO vorhanden ist, ohne die Copy-Fähigkeit zu prüfen | Kopieren nur nach positivem Capability-Nachweis verwenden; sonst kontrollierten Null-/reduzierten Pfad wählen. |
| Fähigkeitsproben | FBO-, Copy- und VAO-Proben prüfen überwiegend Fehler/Status, nicht sichtbare Ausgabe | Zusätzlich echte Draws mit bekannter Geometrie und Zielpixel testen; `glReadPixels` der gepinnten RSXGL-Version ist dafür nicht geeignet. |
| Constant attributes/texture units | Constant Vertex Attributes und drei Texture Units sind im Laufzeitpfad nicht vollständig nachgewiesen | In der PPU-/RSX-Probe gesondert testen oder Renderer reduzieren. |

Diese Punkte sind keine Behauptung, dass RSXGL auf der Konsole bereits
funktioniert. Sie sind aus dem eigenen Codeabgleich abgeleitete Korrektur-
und Testanforderungen.

### Konkrete Übernahme

- RSXGL/EGL, GLSL 130, VBO/Attribute und capability-basierte Fallbacks
  beibehalten.
- ETRs Ausrichtungs-, Flush- und Cache-Invalidierungsprinzipien in die
  RSXGL-Anbindung übernehmen, sofern der jeweilige Codepfad sie benötigt.
- ETRs einfachen UI-Shader-Gedanken „Texture × VertexColor“ als reduzierten
  Fallback dokumentieren, aber keine direkte Shader-/RSX-Implementierung
  übernehmen.
- Die oben genannten vier SuperTux-Prüfpunkte als nächste Renderer-Arbeit
  priorisieren.

## 3. Input und DualShock 3

### ETR

Das produktive Backend ist `src/ps3/source/n_window_ps3.cpp`, nicht die ältere
Demo:

```text
ioPadInit(MAX_PADS)
  -> ioPadGetInfo2 / ioPadGetData(0)
  -> Cache der letzten nicht leeren `padData`
  -> `sampleAxes`/`sampleButtons`
  -> Ereigniswarteschlange mit 64 Einträgen
  -> RenderWindow::pollEvent
```

Wichtig ist das Caching bei `fresh.len != 0`: PSL1GHT füllt die Datenstruktur
bei fehlender neuer Eingabe mit Nullen. Ohne Cache würden gehaltene Tasten
als wiederholte Release-Ereignisse erscheinen.

Zuordnung der neun Backend-Buttons:

| Index | DualShock 3 |
|---:|---|
| 0 | Cross |
| 1 | Circle |
| 2 | Square |
| 3 | Triangle |
| 4 | L1 |
| 5 | R1 |
| 6 | L2 |
| 7 | Start |
| 8 | R2 |

Der analoge Deadzone liegt bei rohen `-30..30` um die Mitte; die Achsen werden
auf ungefähr `-100..100` skaliert. D-Pad-Ereignisse werden als synthetische
X/Y-Achsen mit ±100 erzeugt. XMB `SYSUTIL_EXIT_GAME` wird über einen sysutil-
Callback in `Event::Closed` übersetzt.

ETR hat dabei auch unvollständige API-Stellen: nur Pad 0 wird produktiv
abgefragt, einige Joystick-Queries sind Stubs, und die README-Angabe, der
D-Pad sei im Rennspiel ungemappt, passt nicht zum aktuellen synthetischen
Achsenpfad. Diese Details nicht ungeprüft kopieren.

### Unser Stand

SuperTux verwendet grundsätzlich SDL3-Ereignisse und `InputManager`. Der
Standard-Gamepad-Pfad ist auf PS3 jedoch durch `__PS3__`-Frühaustritte in
`GameControllerManager` deaktiviert; Buttons, Achsen, Controller-Hotplug und
Rumble werden dort nicht verarbeitet. Ein Roh-Joystick-Pfad kann nur nach
Wechsel in den manuellen Modus verwendet werden. Der RSXGL-Pfad hat bereits
einen XMB-Callback, der `SYSUTIL_EXIT_GAME` als `SDL_EVENT_QUIT` weitergibt;
der Headless-/Null-Pfad hat diesen Callback nicht.

### Konkrete Übernahme

- ETRs native `io/pad.h`-Architektur als Referenz für ein PS3-Backend hinter
  unserer bestehenden Input-Abstraktion verwenden.
- Das Caching bei leeren Pads, die Edge-Erkennung und die XMB-Quit-Behandlung
  übernehmen.
- Die Nine-Button-Zuordnung und Deadzone als Ausgangswerte für SuperTux
  prüfen; nicht ETRs rennspiel-spezifische Aktionen kopieren.
- Die unvollständigen ETR-Joystick-Queries und D-Pad-/README-Widersprüche als
  Warnung behandeln; keine acht Joystick-IDs oder ungenutzten APIs kopieren.

## 4. Audio

### ETR: echter Backend-Code, veraltete README

Die aktuelle `src/ps3/source/n_audio_ps3.cpp` ist kein reiner Stub. Sie
implementiert:

- RIFF/WAV-Parsing für PCM 8/16 Bit, mono/stereo;
- Vorbis über `ov_open`, `ov_read_float` und Seek/Looping;
- Resampling und Mixing mit 32 SFX-Voices;
- festes 48-kHz-stereo-libaudio-Interface;
- einen dedizierten PPU-Audio-Thread mit Event Queue, Mutex und DMA-Block-
  Verarbeitung;
- Start, Steuerung und Shutdown.

Der Build linkt entsprechend `-laudio -lvorbisfile -lvorbis -logg`.

Die ETR-README bezeichnet dieselbe Datei weiterhin als gestubbt und spricht
von keiner Wiedergabe. Das ist ein dokumentierter Widerspruch zwischen
README und Quelltext. Der Quelltext beweist eine Implementierung, aber keine
funktionierende Hardware-Ausgabe. Auch `src/audio.cpp` ignoriert den
Rückgabewert der Devices-Initialisierung teilweise; Hardware-Fehler sind
deshalb nicht sauber nach außen getragen.

### Unser Stand

Bei SuperTux sind die WAV-/Ogg-Decoder aus dem PS3-Build ausgeschlossen.
`openal_stub.cpp` stellt No-op-OpenAL-Aufrufe bereit, und
`sound_file_stub.cpp` wirft beim Dekodieren eine Ausnahme. Der Sound-Manager
fällt auf Dummy-Sound-Quellen zurück. Es gibt also derzeit keine echte
PS3-Audioausgabe.

### Konkrete Übernahme

- ETRs Backend als Referenz für libaudio-Threading, 48-kHz-Blockverarbeitung,
  WAV-/Vorbis-Dekodierung und Resampling verwenden.
- Nicht einfach OpenAL durch ETRs eigene Audio-Klasse ersetzen: SuperTuxs
  SoundManager und seine Abstraktion bleiben erhalten; ein passender
  OpenAL-/Decoder-Backend ist getrennt zu bauen und zu verifizieren.
- Die README-/Quelltext-Divergenz in der Projektdokumentation festhalten und
  keine ETR-Audiofunktion als bereits getestet darstellen.

## 5. Dateisystem und Assets

### ETR

ETR verwendet stdio/libpng/Vorbis und POSIX-/streambasiertes Laden statt
PhysFS. Die PS3-Pfade sind explizit:

```text
/dev_hdd0/game/EXTR00001/USRDIR
/dev_hdd0/game/EXTR00001/USRDIR/data
```

Konfiguration, Savegames und Screenshots liegen unter dem installierten
`USRDIR`; Assets liegen unter `USRDIR/data`. Das Paket wird mit
`USRDIR/data` erzeugt, sodass Paketlayout und Laufzeitpfad übereinstimmen.

### Unser Stand

SuperTux behält PhysFS als Abstraktion bei:

- Daten: Standard `/app_home/data`, override über
  `SUPERTUX2_DATA_DIR` beziehungsweise `--datadir`;
- Schreibverzeichnis: Standard `/dev_hdd0/tmp/supertux2`, override über
  `SUPERTUX2_USER_DIR` beziehungsweise `--userdir`;
- Bilder, Fonts und Texturen verwenden PhysFS-IO-Adapter und SDL_image/
  SDL_ttf; Audio-Decoder sind für PS3 derzeit ausgeschlossen.

Das getrennte Benutzerverzeichnis ist sinnvoll und soll bleiben. Der
offene Punkt ist das Asset-Layout: `build-pkg.sh` kopiert derzeit
`data/` in den Paketroot, während der Code `/app_home/data` mountet. Die
vorhandene Paketlistung bestätigt `data/...` im Paketroot und kein
`USRDIR/data/...`. Ob der PS3-Installer ein paket-root-`data/` auf
`/app_home/data` abbildet, lässt sich aus den Repository-Skripten nicht
abschließend ableiten. Deshalb wird dies als **Prüfpunkt mit wahrscheinlicher
Layout-Abweichung** dokumentiert, nicht als bereits nachgewiesener
Installationsfehler.

### Konkrete Übernahme

- PhysFS und das separate `/dev_hdd0/tmp/supertux2`-Benutzerverzeichnis
  beibehalten; keine stdio-Umstellung des ganzen Spiels vornehmen.
- ETRs eindeutiges `USRDIR/data`-Paketlayout als Zielkandidaten übernehmen
  und mit `/app_home/data` auf RPCS3 und echter Konsole verifizieren.
- Bei einem Mount-Fehler nicht nur warnen, sondern den Start mit einer
  nachvollziehbaren Fehlermeldung stoppen; das verhindert ein scheinbar
  gestartetes Spiel ohne Assets.
- Die vorhandenen Overrides `SUPERTUX2_DATA_DIR`/`SUPERTUX2_USER_DIR` für
  die Entwicklung und alternative Installationslayouts beibehalten.

## 6. PKG-Bau und Deployment

### ETR

`src/ps3/tools/build_ps3.sh` ruft den Make-Build und optional
`make_pkg.sh` auf. Der Paketweg ist:

```text
ppu-strip -> sprxlinker -> make_self_npdrm
  -> USRDIR/EBOOT.BIN
  -> USRDIR/data
  -> ICON0.PNG + PARAM.SFO
  -> pkg.py -> etr.pkg
```

Metadaten: `EXTR00001`, Version `01.10`, Content ID
`UP0001-EXTR00001_00-0000000000000001`. Der Titel-ID-Hinweis in der README
(9 Zeichen) ist relevant, weil kurze IDs den Installationsordner verfälschen
können.

Zusätzlich gibt es FTP-Upload- und webMAN-Start-/Close-Skripte für eine
bereits installierte Spielinstallation. Diese sind Deployment-Werkzeuge,
keine PKG-Installation und nicht für den Konsolenstart erforderlich.

### Unser Stand

`build-pkg.sh` verwendet bereits mehrere bessere Praktiken:

- konfigurierbares `BUILD_DIR`, `--skip-build` und parallele Jobs;
- `powerpc64-ps3-elf-strip`, SPRX und NPDRM SELF;
- bevorzugt C-`sfo`/`pkg`-Werkzeuge wegen der Python-Listenproblematik;
- Listenprüfung des ursprünglichen NPDRM-Pakets;
- optionale `package_finalize`-Kopie.

Zu verbessern sind:

- Assets wie bei ETR unter `USRDIR/data` ablegen und das Laufzeit-Mount
  verifizieren;
- eine explizite `APP_VER` und ein SuperTux-Icon statt des Standard-Icons
  setzen;
- nicht nur `USRDIR/EBOOT.BIN`, sondern auch `PARAM.SFO`, `ICON0.PNG`,
  benötigte Shader und repräsentative Spieldaten prüfen;
- den Python-Fallback nicht als gleichwertig verifizierte Paketprüfung
  darstellen;
- die finalisierte `.gnpdrm.pkg` separat prüfen; das `Unsupported Type`-Ergebnis
  des C-Listers wegen des Overwrite-Flags ist kein Korruptionsnachweis.

ETRs Deployment-Ideen können optional als Host-seitiger Arbeitsablauf
übernommen werden, mit Prüfsumme statt nur Dateigröße und eindeutigen
temporären Dateien. Sie dürfen keine Netzwerkabhängigkeit des Konsolenspiels
erzeugen.

## 7. Direkter Abgleich und Abweichungen

| Bereich | ETR-Referenz | Unser aktueller Stand | Abweichung / konkrete Richtung |
|---|---|---|---|
| Renderer | Direkter Fixed-Function-RS X-Shim, Cg, eigene Surfaces | RSXGL/EGL, GLSL 130, GL3-Core/VBO | Shim nicht übernehmen; RSX-Ausrichtungs-/Flush-Disziplin und reduzierte Shader-Idee übernehmen. |
| Input | Natives ioPad, Cache, Events, XMB | SDL3-Grundpfad mit PS3-Stubs | Natives PS3-Backend hinter Abstraktion als nächster Input-Schritt prüfen. |
| Audio | WAV/Vorbis/libaudio-Implementierung vorhanden | OpenAL-/Decoder-Stubs | ETR-Architektur als Referenz für echtes Backend nutzen; README nicht als Wahrheitsquelle. |
| Dateisystem | stdio, feste `USRDIR`-Pfade | PhysFS, `/app_home/data`, separates Userdir | PhysFS beibehalten; Asset-Paketlayout an `USRDIR/data` angleichen und testen. |
| PKG | Kompletter Sign/PKG-Weg, `USRDIR/data` | C-Tools und Listenprüfung bereits vorhanden | C-Tools und Skip-Build beibehalten; Payload-Verifikation, Version, Icon und Layout verbessern. |
| Build | Make, explizite Backends, GNU-Newlib-Hinweise | CMake, gepinnte Portlibs, erfolgreiche PPU-Links | CMake/Pinning beibehalten; explizite Backend-Listen und Newlib-Dokumentation übernehmen. |
| Deployment | FTP-/webMAN-Hilfsskripte | keine Entsprechung | Optional als Host-Workflow, nicht als Pflicht für das Spiel. |

## 8. Prioritäten für die nächsten Etappen

1. **Renderer-Korrekturen (in dieser Etappe umgesetzt; Konsolenprobe offen):**
   NPOT-Probepuffer, Big-endian-Farbigtexturen und Copy-Fallback-Gating
   korrigiert; PPU-Builds und Paketprüfung erfolgreich, echte RSXGL-Probe auf
   der Konsole weiterhin ausstehend.
2. **Input:** natives DualShock-Backend mit ETR-Cache-/Event-Prinzip und
   XMB-Quit in die SuperTux-Abstraktion einbringen.
3. **Audio:** echten WAV-/Vorbis-/libaudio-Pfad als eigenen PS3-Backend-
   Schritt planen; keine Dummy-Ausgabe als Audiofunktion ausgeben.
4. **Assets/PKG:** `USRDIR/data`-Layout und `/app_home/data`-Mount auf
   RPCS3/Konsole verifizieren, dann Paketprüfung und Metadaten ergänzen.
5. **Hardware-Validierung:** Erst nach diesen Schritten über einen
   spielbaren Port sprechen. Cross-Link und Paketstruktur allein genügen
   nicht.

## 9. Dauerhafte Arbeitsregel

Bei jedem späteren Problem in Cross-Compile, Renderer, Input, Audio,
Dateisystem, PKG-Bau oder Konsolen-Debugging wird zuerst in diesem Klon
nachgeschlagen:

```text
/home/marv/Downloads/extreme_tux_racer_ps3
```

Übernommene Code-Teile müssen im Kommentar mit der Quelle
`https://github.com/tpolasek/extreme_tux_racer_ps3` gekennzeichnet werden.
Die Referenz bleibt dauerhaft geklont; ihr Stand wird bei jeder neuen
Analyse notiert. Dokumentationsaussagen der Referenz werden gegen den
aktuellen Quelltext geprüft, insbesondere bei Audio und Renderer.

## Quellen im Referenzrepository

- `src/Makefile.ps3`
- `src/ps3/source/ps3_gl.cpp`
- `src/ps3/source/rsxutil.cpp`
- `src/ps3/source/n_window_ps3.cpp`
- `src/ps3/source/n_audio_ps3.cpp`
- `src/ps3/source/ps3_main.cpp`
- `src/ps3/source/screenshot_ps3.cpp`
- `src/ps3/tools/build_ps3.sh`
- `src/ps3/tools/make_pkg.sh`
- `src/ps3/tools/dev_deploy.sh`
- `src/ps3/tools/dev_launch.sh`
- `src/game_config.cpp`
- `README.md`, `CLAUDE.md`, `docs/compose/reports/ps3-graphics-poc.md`,
  `prompts/ps3_performance_optimization.md`
