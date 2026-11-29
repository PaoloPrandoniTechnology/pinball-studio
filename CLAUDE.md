# Pinball Studio

Flipper 3D con editor, in Godot (`godot/`).

## Versione Godot

- `powershell -ExecutionPolicy Bypass -File scripts/build-godot.ps1` — test e `release/PinballStudio3D.exe`
  (Godot 4.7.2 in `tools/godot`, modalità autonoma con file `._sc_`)
- Test: `tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60 --path godot -s tests/run_tests.gd`
  (aggiungendo `-- nome` si esegue un solo file)
- Schermate: stesso eseguibile con `--path godot -- --screenshot=CARTELLA --shots=3,20 --menu --mode=facile --quality=alta --camera=giocatore`
- Cartelle: `core/` regole e missioni senza grafica, `parts/` un componente per file (segnale `struck`), `table/` formato v3,
  `themes/` grafica e materiali (nome, colori e testi stanno nel file del tavolo), `editor/`, `game/`, `audio/`, `ui/`.
- Regole: 1 unità = 10 cm; fisica Jolt a 480 Hz; ogni impulso passa da `Ball.roll()`, altrimenti la pallina striscia;
  `max_angular_velocity` deve restare alto in `project.godot`.
- Asset esterni ammessi solo con licenza CC0, in `godot/assets/` con la fonte in `assets/FONTI.md`; ogni nuovo download va
  approvato dall'utente indicando nome, fonte e dimensione. Materiali condivisi in `themes/materials.gd`.
- Formato tavolo v3 (`table/table_data.gd`); nessun valore fisso: scarico, corsia e soccorso vengono da `TableInfo`.
  Se cambia il formato, aggiornare `TableData`, `ElementOps`, `EditorProperties` e i test.
- Editor in `editor/`: `ElementOps` e `EditorModel` senza interfaccia; ogni modifica passa da `commit()`, che salva.
  Tavoli utente in `user://tavoli/` (riserva `.bak`, eliminati in `cestino/`); quelli inclusi si aprono come copia.
- Le immagini dell'utente passano solo da `ImageCodec` (dimensioni controllate prima di decodificare); nella
  cronologia di annulla entra la loro chiave, non il contenuto.
- I preset in `table/tables/` (tranne `ragno.json`) si generano con `node scripts/make-presets.cjs`: modificare lo script,
  non i JSON, e rieseguire `tests/test_presets.gd`.
- `table/tables/ragno.json`: le rampe sono allineate ai tiri misurati dei flipper; spostando flipper o rampe, rimisurare.
