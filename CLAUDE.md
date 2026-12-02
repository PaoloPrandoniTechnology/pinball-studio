# Pinball Studio

Flipper 3D con editor, in Godot (`godot/`).

## Versione Godot

- Versione 2 (release v2.0.0, `release/PinballStudio2.exe`, dati in `%APPDATA%\PinballStudio2`). La versione 1
  (tag e release v1.0.0, `PinballStudio3D.exe`, dati in `%APPDATA%\Godot\app_userdata\Pinball Studio`) non si
  tocca; al primo avvio la v2 ne copia tavoli e impostazioni.
- `powershell -ExecutionPolicy Bypass -File scripts/build-godot.ps1` — test e `release/PinballStudio2.exe`
  (Godot 4.7.2 in `tools/godot`, modalità autonoma con file `._sc_`)
- Test: `tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60 --path godot -s tests/run_tests.gd`
  (aggiungendo `-- nome` si esegue un solo file)
- Schermate: stesso eseguibile con `--path godot -- --screenshot=CARTELLA --shots=3,20 --menu --mode=facile --quality=alta --camera=giocatore`
  (`--table=PERCORSO.json`, `--extra` pausa e fine, `--data`, `--editor=pezzi,rampa,forma,controlli,vista,...`;
  la grafica Minima vuole anche `--rendering-method gl_compatibility`)
- Cartelle: `core/` regole e missioni senza grafica, `parts/` un componente per file (segnale `struck`), `table/` formato v4,
  `themes/` grafica e materiali (nome, colori e testi stanno nel file del tavolo), `editor/`, `game/`, `audio/`, `ui/`.
- Regole: 1 unità = 10 cm; fisica Jolt a 480 Hz; ogni impulso passa da `Ball.roll()`, altrimenti la pallina striscia;
  `max_angular_velocity` deve restare alto in `project.godot`.
- All'utente si mostrano mm, ms e m/s (`ui/units.gd`); i dati restano in unità del tavolo. Modalità in `core/modes.gd`:
  `classica` = Simulazione (predefinita, fisica 1:1), `facile` = Allenamento.
- Grafica Minima = motore OpenGL (`gl_compatibility`) scritto in `user://motore.cfg`, vale dal riavvio; senza Vulkan
  Godot ripiega da solo (`fallback_to_opengl3`) e `Stage.minimal()` lo riconosce.
- Asset esterni ammessi solo con licenza CC0, in `godot/assets/` con la fonte in `assets/FONTI.md`; ogni nuovo download va
  approvato dall'utente indicando nome, fonte e dimensione. Materiali condivisi in `themes/materials.gd`.
- Formato tavolo v4 (`table/table_data.gd`, converte v2 e v3); nessun valore fisso: scarico, corsia e soccorso vengono da
  `TableInfo`. Campi, unità, gruppi e limiti di ogni pezzo stanno in `table/part_fields.gd` (`PartFields`): li usano
  proprietà dell'editor e distinta. Se cambia il formato, aggiornare `TableData`, `PartFields`, `ElementOps`,
  `EditorProperties` e i test.
- Editor in `editor/`: `ElementOps` e `EditorModel` senza interfaccia; ogni modifica passa da `commit()`, che salva.
  Tavoli utente in `user://tavoli/` (riserva `.bak`, eliminati in `cestino/`); quelli inclusi si aprono come copia.
  Sette passi in `EditorSteps`; il disegno 2D (`PlanView`) e le esportazioni SVG, DXF e CSV (`PlanExport`) vengono da
  `Schematic`: un pezzo nuovo va disegnato lì.
- Le immagini dell'utente passano solo da `ImageCodec` (dimensioni controllate prima di decodificare); nella
  cronologia di annulla entra la loro chiave, non il contenuto.
- I preset in `table/tables/` (tranne `ragno.json`) si generano con `node scripts/make-presets.cjs`: modificare lo script,
  non i JSON, e rieseguire `tests/test_presets.gd`. `zio-livio.json` (funzione `zioLivio()`) ricostruisce dalla foto
  dell'utente un flipper fatto in casa: gli scostamenti dalla foto servono a far passare la pallina.
- `table/tables/ragno.json`: le rampe sono allineate ai tiri misurati dei flipper; spostando flipper o rampe, rimisurare.
