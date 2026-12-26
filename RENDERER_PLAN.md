# Renderer-Strategie für PS3/RSXGL

## Ziel und Ausgangslage

Der PS3-Renderer soll die vorhandene SuperTux-Renderer-Abstraktion verwenden,
die RSX-GPU über RSXGL ansprechen und modernere OpenGL-3.3-Funktionen nur
verwenden, wenn sie nachweisbar vorhanden sind. Der initiale PS3-Build aus
Etappe 2 bleibt bewusst headless (`VIDEO_NULL`); dieser Plan beschreibt den
nächsten Schritt, nicht einen bereits funktionierenden RSX-Renderer.

Wichtig: RSXGL ist **nicht einfach eine OpenGL-2.x-Implementierung**. Das
Projekt implementiert Teile des OpenGL-3.1-Core-Profils. Der aktuelle
Untersuchungsstand (`gzorin/RSXGL`, Commit `835ecd3b39b0fc96bd09a31b5fe1e93c090bf5f3`)
enthält unter anderem Vertex Arrays, Framebuffer- und Textur-Kopierfunktionen.
Gleichzeitig enthält der Code noch Stubs und TODOs. Die alte `STATUS`-Datei
nennt unter anderem fehlende GLSL-1.40-Funktionen und unveränderte Teilgebiete;
sie darf daher nicht allein als aktuelle Fähigkeitsliste verwendet werden.
Vor jedem Renderer-Schritt sind die tatsächlich gebundenen Funktionen und ihr
Verhalten auf der Konsole zu prüfen.

## Vorhandene SuperTux-Pfade

| Pfad | Technische Basis | Bedeutung für PS3 |
|---|---|---|
| `GL20Context` | Fixed Function, Matrix-Stack, Client-side Vertex Arrays, keine FBO | Kann als Referenz dienen, ist aber wegen der Client Arrays und fehlender FBO nicht ohne Prüfung der RSXGL-Kompatibilität geeignet. |
| `GL33CoreContext` | `GLProgram`, GLSL 330, VAO/VBO, FBO, Displacement und Blur | Enthält die Funktionen, die für RSXGL reduziert oder durch einen GL2/GLSL-1.20-Pfad ersetzt werden müssen. |
| `GLProgram` | Wählt aktuell bei `USE_OPENGLES2` `shader100`, sonst `shader330` | Die Shader-Auswahl ist der natürliche Erweiterungspunkt für ein PS3-Profil. |
| `GLTextureRenderer` | FBO oder `glCopyTexSubImage2D` | Benötigt einen geprüften FBO-/Kopier-Fallback; ein nicht implementiertes `glBlitFramebuffer` oder `glGenerateMipmap` ist kein gültiger Ersatz. |

Die Desktop-Standardpfade bleiben unverändert. PS3-spezifische Auswahl und
Stubs werden hinter `SUPERTUX_PS3` beziehungsweise einem separaten RSXGL-Option-
Schalter gekapselt.

## RSXGL-Fähigkeitsprobe vor der Integration

Zuerst wird ein kleines PPU-Testprogramm mit dem ausgewählten RSXGL-Build gebaut. Es
protokolliert mindestens:

- `GL_VERSION`, `GL_SHADING_LANGUAGE_VERSION` und relevante Erweiterungen;
- Compile-/Link-Status für GLSL 100, 120 und 330;
- VAO-, VBO-, FBO- und `glCheckFramebufferStatus`-Verhalten;
- `glCopyTexSubImage2D`, Texturformate, NPOT-Texturen und Mipmaps;
- die tatsächlich verfügbaren Texture Units und Vertex Attribute.

Ein funktionierender Symbol- oder Header-Nachweis allein gilt nicht als
Fähigkeitsnachweis. Einige RSXGL-Funktionen geben nur einen Fehler oder tun
nichts. Die Probe dient auch dazu, eine konkrete RSXGL-Revision festzulegen,
statt stillschweigend einen anderen Stand zu verwenden.

## Renderer-Architektur

1. Ein PS3-Profil wird über `GLContext` ausgewählt. Der neue Profiltyp kann die
   vorhandenen `GL33CoreContext`-Abläufe wiederverwenden, statt den gesamten
   Painter zu duplizieren.
2. `GLProgram` erhält eine Shader-Profilwahl: GLSL 330 (Desktop),
   GLSL 120 (GL2-kompatibles PS3-Profil) und optional GLSL 100 (maximale
   Kompatibilität). Die Shader werden als separate Assets geladen, nicht durch
   eine unsichere textuelle Ersetzung zur Laufzeit.
3. Vertex-Daten werden bevorzugt in VBOs mit `glVertexAttribPointer` übergeben.
   VAOs werden nur verwendet, wenn die Probe sie bestätigt. Falls VAOs nicht
   funktionieren, bleibt die VBO-/Attribut-Variante der PS3-Pfad.
4. Die vorhandene Aufteilung in Diffuse-, Displacement- und Backbuffer-Textur
   bleibt erhalten, sofern die RSXGL-Texture-Unit-Grenze dies zulässt. Andernfalls
   werden Displacement- und fancy-Effekte reduziert, nicht stillschweigend falsch
   gerendert.
5. Der Fixed-Function-GL20-Pfad bleibt als Desktop-Fallback erhalten. Er wird
   für RSXGL nur verwendet, wenn Matrix-Stack und Client Arrays in der
   ausgewählten RSXGL-Version tatsächlich funktionieren.

## Shader-Portierung

Die GLSL-330-Shader werden für das GL2-Profil wie folgt übersetzt:

| GLSL 330 / GL3.3 | PS3-Profil GLSL 120 | Bemerkung |
|---|---|---|
| `#version 330 core` | `#version 120` | Alternativ GLSL 100 mit den dort nötigen Precision-Qualifikatoren. |
| Vertex `in vec2 position`, `in vec2 texcoord`, `in vec4 diffuse` | `attribute ...` | Attribute bleiben dieselben Namen, damit die vorhandenen Locations funktionieren. |
| Vertex `out ...` | `varying ...` | `texcoord_var` und `diffuse_var` werden zu Varyings. |
| Fragment `in ...` | `varying ...` | Namen und Interpolation bleiben unverändert. |
| `out vec4 fragColor` | `gl_FragColor` | Kein separates Fragment-Ausgabe-Layout verwenden. |
| `texture(...)` | `texture2D(...)` | Sampler bleiben `sampler2D`. |
| `const float TAU = radians(360)` | numerischer Konstantenwert | Vermeidet unnötige Abhängigkeit von neueren Built-ins. |
| Uniform Blocks / UBO (zukünftig) | einzelne Uniforms oder Uniform-Arrays | Der aktuelle Shader benötigt keine UBO; keine UBO einführen. |

Die vorhandene `shader100.vert`/`shader100.frag` kann für den Basis-Pfad wieder-
verwendet werden. Sie enthält bereits `attribute`, `varying`, `texture2D` und
`gl_FragColor`. Sie implementiert jedoch keinen Blur. Für den vollständigen
GL33-Pfad ist deshalb ein separates GLSL-120-Paar nötig.

### Blur und Schleifen

Der GL33-Blur verwendet eine variable Schleifengrenze (`taps`) und einen
`int`-Uniform. GLSL 1.20/1.00 ist bei solchen Schleifen restriktiver. Für den
ersten PS3-Schritt werden:

- `fancy_gfx` und Blur standardmäßig deaktiviert;
- `set_blur()` im PS3-Profil als No-op oder als nicht unterstützt markieren;
- falls Blur später benötigt wird, eine feste Maximalanzahl von Taps mit
  konstanten Schleifengrenzen und ein passender Float-Uniform verwendet.

Displacement ohne Blur kann zunächst über den vorhandenen GLSL-100-Pfad
funktionieren, muss aber mit FBO beziehungsweise Backbuffer-Verhalten getestet
werden.

## FBO und Render-to-Texture-Fallbacks

Die Reihenfolge ist bewusst fähigkeitsbasiert:

1. FBO anlegen, an eine Texture binden und `glCheckFramebufferStatus` prüfen.
   Nur ein vollständiger Framebuffer wird verwendet.
2. Falls FBO nicht verfügbar ist, `glCopyTexSubImage2D` nur nach einem erfolgreichen
   Probe-Test verwenden. Das ist der vorhandene nicht-FBO-Pfad von
   `GLTextureRenderer`.
3. Wenn auch das Kopieren nicht funktioniert, werden Lightmap/Backbuffer-
   Effekte reduziert oder der SDL-Software-Renderer beziehungsweise der Null-
   Renderer als kontrollierten Fallback verwendet. Es werden keine No-op-GL-
   Funktionen als funktionierender Ersatz ausgegeben.
4. `glBlitFramebuffer`, MRT und `glGenerateMipmap` werden nicht vorausgesetzt.
   Sie sind für diesen Port nicht erforderlich.

## Speicher- und Performance-Budget

- Das Debug-ELF aus Etappe 2 ist etwa 172 MB groß. Für die PKG werden Release-
  Flags und Stripping verwendet; Debug-Informationen gehören nicht in das
  Konsolenpaket.
- Die 256 MB XDR-RAM und 256 MB GDDR3-VRAM werden getrennt budgetiert. CPU-
  und GPU-Kopien von Lightmaps/Backbuffern werden vermieden.
- NPOT-Texturen werden nur nach RSXGL-Probe verwendet. Andernfalls werden
  Power-of-two-Padding oder ein Texturatlas mit explizitem Speicherbudget
  eingesetzt.
- Zunächst werden Fancy Effects, Blur, Mipmaps und optionale Displacement-Effekte
  reduziert. Die vorhandenen Downscale-Faktoren der Lightmap/Backbuffer werden
  vor einer höheren Auflösung geprüft.
- Draw Calls und Texturwechsel werden gemessen; das Flush-/Cache-Verhalten von
  RSXGL kann sonst die PPU/RSX-Leistung deutlich verschlechtern.

## Umsetzung in kleinen Etappen

1. RSXGL mit gepinnter Revision und der PS3-Toolchain bauen; Fähigkeitsprobe
   ausführen und Ergebnisse dokumentieren.
2. Shader-Profilauswahl und GLSL-120-Assets hinter einem PS3-Schalter einführen;
   Desktop-Shader und -Kontexte unverändert lassen.
3. VBO-/VAO- und FBO-Fallbacks umsetzen und mit der Probe absichern.
4. Den PS3-OpenGL-Build mit `ENABLE_OPENGL=ON` konfigurieren; bis dahin bleibt
   der headless Build der gültige Stand.
5. Auf der Konsole Texturquads, Gradienten, Rotation, Lightmap, Displacement,
   Blur an/aus, Fenstergrößenänderung und Speichern/Laden testen.

## Nicht-Ziele für den ersten RSX-Renderer

Geometry Shader, Transform Feedback, Uniform Buffer Objects, Compute Shader,
MRT und vollständige OpenGL-3.3-Core-Funktionalität sind nicht Bestandteil
des ersten PS3-Ziels. Sie werden nur nachportiert, wenn RSXGL sie tatsächlich
implementiert und das Speicherbudget dies erlaubt.

## Umsetzungsstand RSXGL

Die gepinnte RSXGL-Revision meldet intern GLSL 1.30 (`GLSLVersion = 130`), nicht
nur GLSL 1.20. Der PS3-Profilpfad verwendet deshalb `shader130.*` mit
`attribute`/`varying`, `texture2D` und `gl_FragColor`. Da RSXGLs
`glUniformMatrix3fv` ein No-op ist, verwenden die PS3-Pfade `glUniformMatrix4fv`
und mat4-Matrizen. Die Desktop-Pfade mit GLSL 330 und mat3 bleiben unverändert.

`RsxglContext` initialisiert EGL direkt und prüft NPOT, FBO, Textur-Kopieren und VAO zur Laufzeit. Wenn weder FBO noch Kopieren verfügbar ist, wird der Null-Renderer gewählt. Screenshots und Pixel-Picking sind bei dieser RSXGL-Revision deaktiviert, da deren `glReadPixels` keine Pixel kopiert.
`GLVideoSystem` verwendet für PS3 keine SDL_GL-Kontexte mehr, sondern
`eglSwapBuffers`; SDLs Dummy-Video-Treiber dient nur noch für die gemeinsame
SDL-Fenster-/Ereignisverwaltung. Ein EGL- oder Shader-Fehler führt zum
Null-Renderer-Fallback. FBO und VAO werden capability-basiert ausgewählt;
`glGetIntegerv(GL_VIEWPORT)` wird im PS3-Screenshot-Pfad nicht mehr verwendet.
Blur wird vorerst auf einen einzelnen Tap reduziert. Der separate PPU-Build
`build-ps3-rsxgl/supertux2` und die Repository-Probe wurden erfolgreich
cross-kompiliert und gelinkt. Diese Änderungen sind weiterhin Console-
Verifikation unterworfen; ein erfolgreicher Cross-Link allein beweist keine
funktionierende GPU-Ausgabe.

## Renderer-Härtung nach dem ETR-Referenzabgleich

Die aktuelle Etappe korrigiert drei konkrete Punkte aus dem Abgleich mit
`extreme_tux_racer_ps3`:

- Die NPOT-Probe verwendet für ihre 3×5-RGBA-Textur jetzt einen vollständigen
  60-Byte-Puffer statt nur eines Pixels.
- Texturen mit fester Farbe werden im `SUPERTUX_PS3_RSXGL`-Pfad als explizite
  `uint8_t[R,G,B,A]`-Bytes hochgeladen. Das berücksichtigt die Big-endian-PPU;
  die Desktop-Packung über `Color::rgba()` bleibt unverändert. Die
  Byte-Reihenfolge orientiert sich an der ETR-Referenz
  (`src/ps3/source/ps3_gl.cpp`).
- `GLContext::supports_copy()` ermöglicht eine capability-basierte Absicherung
  des Copy-Fallbacks. Desktop-Kontexte behalten den bisherigen Standard
  (`true`); der PS3-GL33-Kontext fragt `ps3_gl_supports_copy()` ab. Fehlen
  sowohl ein vollständiger FBO als auch ein unterstützter Copy, wird ein
  kontrollierter Fehler ausgelöst statt eines ungültigen Kopieraufrufs.
  Der Renderzustand wird erst nach erfolgreicher Vorbereitung gesetzt.

Verifiziert wurden der vollständige PPU-Compile-/Link-Lauf für
`build-ps3-rsxgl` und der separate Headless-Build `build-ps3`; beide endeten
mit Exit-Code 0. Das RSXGL-Ergebnis ist ein statisches Big-endian-PowerPC64-
ELF. Ein Konsolenstart, eine visuelle Probe oder ein nachgewiesener
Copy-/FBO-Laufzeitpfad bleiben offen.

## Quellen

- [RSXGL README](https://github.com/gzorin/RSXGL/blob/master/README.md)
- [RSXGL STATUS](https://github.com/gzorin/RSXGL/blob/master/STATUS)
- [RSXGL Compiler-Kontext](https://github.com/gzorin/RSXGL/blob/master/src/library/compiler_context.cc)
- [SuperTux GLVideoSystem](https://github.com/SuperTux/supertux/blob/master/src/video/gl/gl_video_system.cpp)
- [SuperTux GLProgram](https://github.com/SuperTux/supertux/blob/master/src/video/gl/gl_program.cpp)
- [SuperTux GLTextureRenderer](https://github.com/SuperTux/supertux/blob/master/src/video/gl/gl_texture_renderer.cpp)
