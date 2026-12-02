# 🕹️ Pinball Studio 2

**Un simulatore di flipper in 3D, e un tavolo da disegno per progettarne di veri.**

Pinball Studio è un flipper per Windows con dieci tavoli, fisica in scala reale e un **editor professionale**:
disegni il tuo flipper in millimetri, pezzo per pezzo, lo provi subito in 3D e ne esporti il disegno 1:1 con la
distinta dei pezzi. Così puoi collaudare una macchina vera prima di costruirla.

Non serve saper programmare. Non serve la connessione a internet. Non si installa nulla.

![Una partita sul tavolo Il Ragno Notturno](docs/immagini/partita.jpg)

## 🆕 Novità della versione 2

- **Simulazione**: fisica reale 1:1, senza aiuti. Per imparare c'è la modalità **Allenamento**.
- **Editor come disegno tecnico**: vista dall'alto in millimetri, griglia da 1, 5 o 10 mm, righelli, quote e misura.
  L'anteprima 3D è a un tasto (`V`).
- **Sette passi guidati**, dal piano alla prova, con i controlli che dicono cosa manca.
- **Si modifica tutto**: misure, forza, corsa e tempi dei flipper, il lanciatore, rimbalzi e attriti di ogni pezzo,
  l'inclinazione del piano.
- **Pezzi nuovi**: elevatore a coclea con la rampa che scende dall'alto, paletti, guide in metallo, legno, plastica o
  gomma, kickback, lampadine a vista, cupole flasher, inserti rotondi nel piano.
- **Disegno 1:1 in SVG e DXF** e **distinta dei pezzi** in CSV per Excel.
- **Grafica Minima** per i PC deboli o senza Vulkan, e meno lavoro per la scheda video anche in Alta.
- **Dati in partita**: velocità della pallina e ultimo evento.
- Nuovo tavolo **«Zio Livio»**, ricostruito dalla foto di un flipper fatto in casa.

## ⬇️ Scarica e gioca

1. Vai alla pagina **[Ultima versione](../../releases/latest)**.
2. Scarica il file **`PinballStudio2.exe`** (circa 180 MB).
3. Fai doppio clic. Fine.

La **versione 1** resta disponibile nella release [v1.0.0](../../releases/tag/v1.0.0) (`PinballStudio3D.exe`). Le due
versioni tengono i dati in cartelle diverse e possono stare sullo stesso computer; al primo avvio la versione 2 copia
i flipper che avevi creato con la 1.

> **Windows mostra «PC protetto da Windows»?** Succede perché il programma non ha una firma digitale a pagamento.
> Clicca **Ulteriori informazioni** e poi **Esegui comunque**. Se non ti fidi, non eseguirlo: puoi sempre
> [costruirlo tu dal codice](#-per-chi-sviluppa).

**Cosa serve:** Windows 10 o 11 a 64 bit. Con una scheda video Vulkan (quasi tutte quelle degli ultimi anni) hai la
grafica completa; senza Vulkan il gioco parte da solo con la grafica **Minima**. È stato provato su un portatile con
NVIDIA RTX 3060; se sul tuo computer scatta, scegli la grafica **Bassa** o **Minima**.

## Indice

- [Il menu](#-il-menu)
- [Come si gioca](#-come-si-gioca)
- [I dieci flipper inclusi](#-i-dieci-flipper-inclusi)
- [Progetta il tuo flipper](#%EF%B8%8F-progetta-il-tuo-flipper)
- [Dal disegno al flipper vero](#-dal-disegno-al-flipper-vero)
- [Salvare e condividere](#-salvare-e-condividere)
- [Se qualcosa non va](#-se-qualcosa-non-va)
- [Per chi sviluppa](#-per-chi-sviluppa)

## 🏠 Il menu

![Il menu principale](docs/immagini/menu.jpg)

| Voce | A cosa serve |
|---|---|
| **Gioca** | inizia la partita sul tavolo scelto |
| **Tavolo** | sceglie quale flipper giocare |
| **Crea o modifica flipper** | apre l'editor |
| **Modalità** | **Simulazione** (fisica reale, nessun aiuto) oppure **Allenamento** |
| **Grafica** | Alta, Media, Bassa o **Minima** (per i PC senza Vulkan; vale dal prossimo avvio) |
| **Visuale** | dal posto del giocatore, oppure che segue la pallina |
| **Volume** | Muto, Basso, Medio, Alto |
| **Dati in partita** | mostra la velocità della pallina e l'ultimo evento |

![La scelta del tavolo](docs/immagini/scelta-tavolo.jpg)

## 🎮 Come si gioca

L'obiettivo di un flipper è semplice: **non far cadere la pallina** in fondo al tavolo e colpire i bersagli giusti
per fare punti.

![La schermata di aiuto nel gioco](docs/immagini/come-si-gioca.jpg)

### Comandi

| Azione | Tastiera | Mouse | Gamepad |
|---|---|---|---|
| Flipper sinistro | `←` oppure `Z` | tasto sinistro | LB o grilletto sinistro |
| Flipper destro | `→`, `-` oppure `M` | tasto destro | RB o grilletto destro |
| Lanciare la pallina | tieni premuto `Spazio` o `↓`, poi rilascia | tasto centrale | A |
| Colpetto al tavolo | `X` o `↑` | | Y |
| Cambiare visuale | `C` | | Back |
| Pausa | `Esc` o `P` | | Start |
| Ricominciare | `R` | | |

Più tieni premuto il tasto di lancio, più forte parte la pallina. Tutti i flipper dello stesso lato scattano insieme.

### La prima partita

1. Tieni premuto `Spazio` e rilascia.
2. Quando la pallina arriva vicino a un flipper, premi il tasto di quel lato.
3. Guarda il **suggerimento in basso a sinistra**: ti dice cosa colpire.
4. Segui le **frecce luminose** sul tavolo.
5. Completa le missioni elencate in alto a destra, poi colpisci il **finale**: parte il multiball.

### Cosa c'è da sapere

- **Ball save:** nei primi secondi, se la pallina cade, ti viene restituita.
- **Combo:** colpi ravvicinati moltiplicano i punti, fino a ×6.
- **Bonus corsie:** accendendo tutte le corsie in alto il bonus cresce, fino a ×5.
- **Multiball:** più palline insieme, il momento più spettacolare.
- **Tilt:** puoi dare colpetti al tavolo, ma se esageri i flipper si bloccano.

### Simulazione o Allenamento?

| | Simulazione | Allenamento |
|---|---|---|
| Velocità | reale | rallentata (78%) |
| Flipper | misure del disegno | più lunghi dell'11% |
| Palline | 3 | 5 |
| Ball save | 8 secondi | 25 secondi |
| Uscite laterali | aperte | protette |
| Suggerimenti | solo al lancio | sempre |
| Missioni | più lunghe | più brevi |

Questi sono i valori dei tavoli inclusi: nei tuoi puoi cambiarli, insieme all'inclinazione del piano.

![La partita in pausa](docs/immagini/pausa.jpg)

![Fine partita con record](docs/immagini/fine-partita.jpg)

![La visuale che segue la pallina](docs/immagini/visuale-segui.jpg)

## 🎡 I dieci flipper inclusi

I temi sono originali e si ispirano ai generi dei grandi flipper classici: castelli, marziani, case stregate,
viaggi nel tempo, avventure, circo, mostri. Pinball Studio non è collegato ad alcun produttore o marchio.

### Il Ragno Notturno
Città di notte, ragnatele e criminali da fermare. Si vede nella prima immagine di questa pagina.

### Zio Livio
Ricostruito dalla foto di un flipper fatto in casa: al centro una **coclea** solleva la pallina e la lascia su una
rampa a spirale che gira sopra la piattaforma, un terzo flipper in alto a destra, i kickback nelle corsie di fuga e
una piastra con l'elastico e i bersagli a caduta.

![Zio Livio](docs/immagini/tavolo-zio-livio.jpg)

### Assedio al Castello
Abbatti le mura, scala le torri, conquista il castello.

![Assedio al Castello](docs/immagini/tavolo-castello.jpg)

### Invasione da Marte
Colpisci i dischi volanti, evacua la città e affronta la nave madre.

![Invasione da Marte](docs/immagini/tavolo-marte.jpg)

### La Villa degli Spettri
Evoca gli spiriti, apri la cripta, partecipa alla seduta.

![La Villa degli Spettri](docs/immagini/tavolo-villa.jpg)

### Oltre l'Orologio
Carica l'orologio e attraversa i portali prima di mezzanotte.

![Oltre l'Orologio](docs/immagini/tavolo-orologio.jpg)

### Il Tempio Perduto
Idoli, ponti sospesi e la camera del tesoro.

![Il Tempio Perduto](docs/immagini/tavolo-tempio.jpg)

### Rapide Selvagge
Scendi le rapide fino alla grande cascata.

![Rapide Selvagge](docs/immagini/tavolo-rapide.jpg)

### Gran Circo Elettrico
Giocolieri, trapezio e uomo cannone, con cinque palline insieme.

![Gran Circo Elettrico](docs/immagini/tavolo-circo.jpg)

### La Laguna del Mostro
Cala le reti, accendi le boe e fai emergere il mostro.

![La Laguna del Mostro](docs/immagini/tavolo-abisso.jpg)

## ✏️ Progetta il tuo flipper

**Non sei limitato ai tavoli inclusi: puoi creare tutti i flipper che vuoi**, partendo da zero o da una copia di uno
esistente. L'editor è un **disegno tecnico visto dall'alto, in millimetri**: ogni pezzo ha le sue misure vere, e
quello che disegni è quello che costruiresti.

![L'editor con il disegno tecnico del Ragno Notturno](docs/immagini/editor-pezzi.jpg)

In alto ci sono i menu **File**, **Modifica**, **Vista** e **Strumenti**, a sinistra i sette passi con i pezzi da
aggiungere, al centro il disegno con griglia, righelli e quote, a destra le proprietà del pezzo scelto.

### I sette passi

Il segno accanto a ogni passo dice se è a posto (✓), se c'è un avviso (!) o un errore (✖).

| Passo | Che cosa fai |
|---|---|
| 1. Piano | misure del tavolo, vetro, linea di scarico, inclinazione; trascini i punti del contorno |
| 2. Flipper e lancio | flipper, lanciatore e cancelletto, sling-shot, kickback, paletti e guide della parte bassa |
| 3. Componenti | bumper, bersagli, corsie, buche e passaggi sotterranei, rampe, elevatore a coclea |
| 4. Luci | inserti nel piano, frecce, lampadine a vista, cupole flasher |
| 5. Regole | missioni, finale con multiball, valori di Allenamento e Simulazione |
| 6. Aspetto | titolo, colori, materiali, immagini, disegni sul piano, scritte, emblemi |
| 7. Prova ed esporta | l'elenco di tutti i controlli; si prova con `P`, si esporta dal menu File |

![Il passo Piano con il contorno del tavolo](docs/immagini/editor-forma.jpg)

![Il passo Prova ed esporta con i controlli](docs/immagini/editor-controlli.jpg)

### Il tuo primo flipper in cinque minuti

1. Dal menu scegli **Crea o modifica flipper**.
2. Menu **File → Nuovo flipper**: ottieni un tavolo vuoto ma già giocabile.
3. Nel passo **Componenti** clicca *Bumper*, poi clicca sul disegno. Ripeti con ciò che vuoi.
4. Nel passo **Aspetto** scegli titolo e colori.
5. Premi **▶ Prova** (o `P`) per giocarlo. Con `Esc` torni a modificarlo.

Il salvataggio è **automatico**: ogni modifica viene conservata, e puoi sempre tornare indietro con `Ctrl+Z`.

Ecco un flipper costruito da zero con questi strumenti, nel disegno tecnico:

![Un flipper nuovo nel disegno tecnico](docs/immagini/nuovo-editor.jpg)

e nell'anteprima 3D:

![Lo stesso flipper in 3D](docs/immagini/nuovo-3d.jpg)

### I pezzi

| Pezzo | Che cosa fa |
|---|---|
| Flipper | le palette che comandi tu: lunghezza, raggi, forza, corsa e tempi si cambiano |
| Lanciatore | il punto da cui parte la pallina, con la forza minima e massima |
| Cancelletto | lascia passare in un solo verso, in cima alla corsia di lancio |
| Sling-shot | il triangolo elastico sopra i flipper |
| Kickback | rilancia in gioco la pallina che scende in una corsia di fuga |
| Paletto | un perno con l'anello di gomma |
| Guida | una parete in metallo, legno, plastica o gomma, dritta o a più tratti |
| Bumper | respinge la pallina con forza |
| Bersaglio | fisso o a caduta; quelli a caduta formano un banco da abbattere |
| Corsia | si accende al passaggio |
| Buca | cattura la pallina e la rilancia, anche da un altro punto del tavolo |
| Girandola | gira e dà punti |
| Magnete | trattiene la pallina e la scaglia via |
| Rampa | porta la pallina in alto, sopra il tavolo |
| Elevatore a coclea | solleva la pallina con una vite e la lascia su una rampa che scende al piano |
| Luce | inserto nel piano, freccia, lampadina a vista o cupola flasher |
| Scritta, Emblema | testi e disegni sul tavolo |

**Per modificare un pezzo:** cliccalo. A destra compaiono le sue proprietà, divise in gruppi (Posizione, Misure,
Meccanica, Aspetto, Punteggio, Avanzate); le misure sono in millimetri. Trascinando un riquadro, o con `Maiusc`+clic,
selezioni più pezzi insieme; dal menu **Modifica** li allinei e li distribuisci.

### Le rampe e l'elevatore

Selezionando una rampa vedi i suoi punti numerati, dall'ingresso all'uscita. Trascinali per disegnare il percorso e
regola a destra l'altezza di ciascuno. L'elevatore a coclea ha la sua rampa d'uscita, che parte dalla cima.

![La modifica di una rampa](docs/immagini/editor-rampa.jpg)

> Consiglio: l'ingresso deve toccare il piano e stare dove arrivano i tiri dei flipper. Prova spesso con `P`.

### Regole e aspetto

Nel passo **Regole** scrivi fino a **quattro missioni** (scegli cosa contare e quante volte), il **finale con
multiball** da 2 a 6 palline, e i valori di Allenamento e Simulazione: palline, ball save, velocità, lunghezza dei
flipper, inclinazione.

![Il passo Regole](docs/immagini/editor-gioco.jpg)

Nel passo **Aspetto** scegli titolo, sottotitolo ed emblema, lo **sfondo**, i materiali del mobile e delle guide,
tutti i colori, i disegni sul piano, le scritte di gioco e **le tue immagini** PNG o JPG per il piano e il tabellone.

![Il passo Aspetto](docs/immagini/editor-aspetto.jpg)

### Anteprima 3D

Il tasto `V` (o il pulsante in alto) mostra il tavolo come apparirà in partita; premendolo di nuovo torni al disegno.

![L'anteprima 3D nell'editor](docs/immagini/editor-vista-3d.jpg)

### Scorciatoie dell'editor

| Tasto o mouse | Azione |
|---|---|
| Rotella | zoom |
| Trascina con tasto destro | sposta il disegno (in 3D ruota la vista) |
| `Ctrl+Z` / `Ctrl+Y` | annulla / ripeti |
| `Ctrl+D` | duplica |
| `Ctrl+S` | salva subito |
| `M` | copia speculare |
| `Q` / `E` | ruota di 15 gradi (con `Maiusc` di un grado) |
| `+` / `-` | ingrandisci / rimpicciolisci il pezzo |
| Frecce | sposta di 5 mm (con `Maiusc` di 1 mm) |
| `Canc` | elimina |
| `C` | curva un punto del contorno |
| `G` | griglia sì o no |
| `R` | misura la distanza tra due punti |
| `V` | disegno 2D o anteprima 3D |
| `F` | adatta alla finestra |
| `P` o `F5` | prova il tavolo |
| `Esc` | annulla la scelta |

## 📐 Dal disegno al flipper vero

Dal menu **File → Esporta disegno e distinta (SVG, DXF, CSV)…** scegli una cartella e ottieni tre file:

- **SVG** in scala 1:1, da stampare o da aprire con Inkscape e Illustrator;
- **DXF** in millimetri, per CAD, taglio laser e fresatrici, con i livelli **CONTORNO**, **FORI**, **PEZZI** e
  **TESTI**;
- **CSV** con la distinta dei pezzi, che si apre con Excel: tipo, quantità, posizione e misure di ognuno.

Prima di esportare, il passo **Prova ed esporta** ti dice se qualcosa non torna: pezzi fuori dal tavolo, corsia di
lancio senza uscita, rampe troppo ripide.

## 💾 Salvare e condividere

Il menu **File → Libreria…** raccoglie tutti i flipper.

![La libreria dei flipper](docs/immagini/editor-libreria.jpg)

- **Apri**, **Duplica**, **Elimina** (con conferma; il file finisce in un cestino).
- I tavoli inclusi non si rovinano: modificandoli ne ottieni una **copia**.
- **File → Esporta il flipper…** crea un unico file `.flipper`, immagini comprese, da mandare a chi vuoi.
- **File → Importa un file…** aggiunge un flipper ricevuto. Non sovrascrive mai i tuoi.

I tuoi tavoli sono in questa cartella (incolla l'indirizzo in Esplora file):

```
%APPDATA%\PinballStudio2\tavoli
```

## ❓ Se qualcosa non va

| Problema | Cosa fare |
|---|---|
| «PC protetto da Windows» | *Ulteriori informazioni* → *Esegui comunque* |
| Il gioco scatta | menu → *Grafica: Bassa*, oppure *Minima* e riavvio |
| Non si sente nulla | menu → *Volume* |
| «Questo tavolo non si può giocare» | aprilo nell'editor: il passo *Prova ed esporta* elenca gli errori, e un clic porta al pezzo |
| «Lanciatore fuori dal tavolo» | passo *Flipper e lancio*: trascina il lanciatore dentro il contorno, oppure `Ctrl+Z` |
| La pallina non sale sulla rampa | abbassa i punti più alti o sposta l'ingresso sulla linea di tiro |
| Il gioco non si avvia | aggiorna i driver della scheda video |

## 💻 Per chi sviluppa

Il gioco è scritto in GDScript con [Godot 4.7.2](https://godotengine.org/) (fisica Jolt a 480 Hz).

1. Scarica Godot 4.7.2 standard in `tools/godot/`, crea nella stessa cartella un file vuoto di nome `._sc_`
   e installa i template di esportazione Windows x86_64.
2. Esegui:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build-godot.ps1
```

Lo script lancia i test e crea `release/PinballStudio2.exe`. Il codice della versione 1 resta nel tag `v1.0.0`.

| Cartella | Contenuto |
|---|---|
| `godot/core` | regole, punteggio, missioni |
| `godot/parts` | un file per ogni pezzo del flipper |
| `godot/table` | formato dei tavoli, misure dei pezzi e flipper inclusi |
| `godot/editor` | l'editor, il disegno tecnico e le esportazioni |
| `godot/themes` | materiali, sfondi, effetti grafici |
| `godot/tests` | test automatici |
| `scripts` | esportazione e generazione dei flipper inclusi |

## 🙏 Crediti e licenze

- Motore: [Godot Engine](https://godotengine.org/), licenza MIT (vedi [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)).
- Texture e cieli: [ambientCG](https://ambientcg.com/) e [Poly Haven](https://polyhaven.com/), licenza CC0
  (elenco in [godot/assets/FONTI.md](godot/assets/FONTI.md)).
- Suoni e modelli 3D sono generati dal codice.
- Realizzato con l'aiuto di [Claude Code](https://claude.com/claude-code).

Il codice e i contenuti originali di Pinball Studio sono distribuiti con **licenza MIT**: puoi usarli, modificarli e
ridistribuirli, anche per scopi commerciali, conservando l'avviso di copyright. Il testo è nel file [LICENSE](LICENSE).
Godot e le texture mantengono le licenze indicate sopra.

Buona partita! 🎯
