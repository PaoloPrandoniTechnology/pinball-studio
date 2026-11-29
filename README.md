# 🕹️ Pinball Studio

**Un flipper in 3D da giocare… e da inventare.**

Pinball Studio è un gioco di flipper per Windows con nove tavoli a tema, grafica 3D con luci e riflessi, missioni,
multiball e un **editor completo**: puoi creare **tutti i flipper nuovi che vuoi, come li vuoi**. Cambi la forma del
tavolo, aggiungi i pezzi, scegli colori e immagini, inventi le missioni, e li giochi subito.

Non serve saper programmare. Non serve la connessione a internet. Non si installa nulla.

![Una partita sul tavolo Il Ragno Notturno](docs/immagini/partita.jpg)

## ⬇️ Scarica e gioca

1. Vai alla pagina **[Ultima versione](../../releases/latest)**.
2. Scarica il file **`PinballStudio3D.exe`** (circa 180 MB).
3. Fai doppio clic. Fine.

> **Windows mostra «PC protetto da Windows»?** Succede perché il programma non ha una firma digitale a pagamento.
> Clicca **Ulteriori informazioni** e poi **Esegui comunque**. Se non ti fidi, non eseguirlo: puoi sempre
> [costruirlo tu dal codice](#-per-chi-sviluppa).

**Cosa serve:** Windows 10 o 11 a 64 bit e una scheda video con supporto Vulkan (in pratica quasi tutte quelle degli
ultimi anni). È stato provato su un portatile con NVIDIA RTX 3060; se sul tuo computer scatta, scegli la grafica
**Media** o **Bassa**.

## Indice

- [Il menu](#-il-menu)
- [Come si gioca](#-come-si-gioca)
- [I nove flipper inclusi](#-i-nove-flipper-inclusi)
- [Crea il tuo flipper](#-crea-il-tuo-flipper-come-vuoi-tu)
- [L'editor, scheda per scheda](#-leditor-scheda-per-scheda)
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
| **Difficoltà** | **Facile** (consigliata) oppure **Classica** |
| **Grafica** | Alta, Media o Bassa |
| **Visuale** | fissa dal posto del giocatore, oppure che segue la pallina |
| **Volume** | Muto, Basso, Medio, Alto |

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

Più tieni premuto il tasto di lancio, più forte parte la pallina.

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

### Facile o Classica?

| | Facile | Classica |
|---|---|---|
| Velocità | rallentata | reale |
| Palline | 5 | 3 |
| Ball save | lungo | breve |
| Uscite laterali | protette | aperte |
| Suggerimenti | sempre | solo al lancio |
| Missioni | più brevi | più lunghe |

Questi sono i valori dei tavoli inclusi: nei tuoi puoi cambiarli.

![La partita in pausa](docs/immagini/pausa.jpg)

![Fine partita con record](docs/immagini/fine-partita.jpg)

![La visuale che segue la pallina](docs/immagini/visuale-segui.jpg)

## 🎡 I nove flipper inclusi

I temi sono originali e si ispirano ai generi dei grandi flipper classici: castelli, marziani, case stregate,
viaggi nel tempo, avventure, circo, mostri. Pinball Studio non è collegato ad alcun produttore o marchio.

### Il Ragno Notturno
Città di notte, ragnatele e criminali da fermare. Si vede nella prima immagine di questa pagina.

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

## ✨ Crea il tuo flipper, come vuoi tu

**Non sei limitato ai tavoli inclusi: puoi creare flipper nuovi senza limiti**, partendo da zero o modificando
una copia di uno esistente. Decidi tu:

- la **forma** del tavolo, punto per punto, con angoli o curve;
- **quanti pezzi** mettere, dove, quanto grandi e quanti punti danno;
- il percorso e l'altezza delle **rampe**;
- **colori**, materiali, sfondo, disegni e **le tue immagini**;
- **titolo**, scritte, **missioni**, finale e difficoltà.

### Il tuo primo flipper in cinque minuti

1. Dal menu scegli **Crea o modifica flipper**.
2. Clicca **Libreria…** e poi **+ Nuovo flipper**: ottieni un tavolo vuoto ma già giocabile.
3. Nella scheda **Pezzi** clicca *Bumper*, poi clicca sul tavolo. Ripeti con ciò che vuoi.
4. Nella scheda **Aspetto** scegli titolo e colori.
5. Premi **▶ PROVA** (o `P`) per giocarlo. Con `Esc` torni a modificarlo.

Il salvataggio è **automatico**: ogni modifica viene conservata, e puoi sempre tornare indietro con `Ctrl+Z`.

Ecco un flipper costruito da zero con questi strumenti, in modifica dall'alto:

![Un flipper nuovo visto dall'alto nell'editor](docs/immagini/nuovo-editor.jpg)

in anteprima 3D:

![Lo stesso flipper in 3D](docs/immagini/nuovo-3d.jpg)

e mentre lo si gioca:

![Lo stesso flipper durante la partita](docs/immagini/nuovo-partita.jpg)

## 🔧 L'editor, scheda per scheda

### Scheda «Pezzi»

A sinistra c'è l'elenco dei pezzi. Clicchi un nome, poi clicchi sul tavolo.

![La scheda Pezzi](docs/immagini/editor-pezzi.jpg)

| Pezzo | Che cosa fa |
|---|---|
| Flipper | le palette che comandi tu |
| Bumper | respinge la pallina con forza |
| Sling-shot | il triangolo elastico sopra i flipper |
| Bersaglio | si colpisce; quelli «a caduta» formano un banco da abbattere |
| Corsia | si accende al passaggio |
| Rampa | porta la pallina in alto, sopra il tavolo |
| Buca | cattura la pallina e la rilancia |
| Girandola | gira e dà punti |
| Magnete | trattiene la pallina e la scaglia via |
| Guida | un binario di metallo |
| Cancelletto | lascia passare in un solo verso |
| Luce / freccia | indica al giocatore dove tirare |
| Scritta | un testo sul tavolo |
| Emblema | un disegno: ragno, corona, teschio, fulmine e altri |
| Lanciatore | il punto da cui parte la pallina |

**Per modificare un pezzo:** cliccalo. A destra compaiono le sue proprietà; sul tavolo trovi le maniglie:
la **verde** ruota, la **gialla** ridimensiona. Trascinando un riquadro selezioni più pezzi insieme.

### Le rampe

Selezionando una rampa vedi i suoi punti numerati, da **IN** (ingresso) a **FINE** (uscita). Trascinali per
disegnare il percorso e regola a destra l'altezza di ciascuno.

![La modifica di una rampa](docs/immagini/editor-rampa.jpg)

> Consiglio: l'ingresso deve toccare il piano (altezza 0) e stare dove arrivano i tiri dei flipper.
> Prova spesso con `P`.

### Scheda «Forma»

Trascina i punti del contorno, clicca un **+** per aggiungerne uno, premi `C` per rendere curvo un angolo.
Puoi anche cambiare larghezza e lunghezza.

![La scheda Forma](docs/immagini/editor-forma.jpg)

> Quando cambi forma, controlla che **lanciatore**, corsia di lancio e guide siano ancora dentro il tavolo.

### Scheda «Aspetto»

Titolo, sottotitolo ed emblema; **sfondo** (città, sala giochi, spazio, bosco, acqua, studio buio); materiali del
mobile e delle guide; tutti i colori; disegni sul piano (ragnatele, raggiere, anelli) che puoi trascinare;
scritte di gioco; e **le tue immagini** PNG o JPG per il piano e per il tabellone.

![La scheda Aspetto](docs/immagini/editor-aspetto.jpg)

### Scheda «Gioco»

Fino a **quattro missioni** (scegli cosa contare e quante volte), il **finale con multiball** da 2 a 6 palline, e
le regole di Facile e Classica: numero di palline, ball save, velocità, lunghezza dei flipper, inclinazione.

![La scheda Gioco](docs/immagini/editor-gioco.jpg)

### Vista 3D

Il pulsante **Vista** (o il tasto `V`) mostra il tavolo come apparirà in partita.

![La vista 3D dell'editor](docs/immagini/editor-vista-3d.jpg)

### Scorciatoie dell'editor

| Tasto o mouse | Azione |
|---|---|
| Rotella | zoom |
| Trascina con tasto destro | sposta la vista (in 3D la ruota) |
| `Ctrl+Z` / `Ctrl+Y` | annulla / ripeti |
| `Ctrl+D` | duplica |
| `M` | copia speculare |
| `Q` / `E` | ruota (con `Maiusc` di un grado) |
| `+` / `-` | ingrandisci / rimpicciolisci |
| Frecce | sposta di poco |
| `Canc` | elimina |
| `C` | curva un punto (scheda Forma) |
| `G` | griglia sì o no |
| `V` | vista dall'alto o 3D |
| `F` | inquadra tutto |
| `P` o `F5` | prova il tavolo |

## 💾 Salvare e condividere

Il pulsante **Libreria…** raccoglie tutti i flipper.

![La libreria dei flipper](docs/immagini/editor-libreria.jpg)

- **Apri**, **Duplica**, **Elimina** (con conferma; il file finisce in un cestino).
- I tavoli inclusi non si rovinano: modificandoli ne ottieni una **copia**.
- **Esporta…** crea un unico file `.flipper`, immagini comprese, da mandare a chi vuoi.
- **Importa un file…** aggiunge un flipper ricevuto. Non sovrascrive mai i tuoi.

I tuoi tavoli sono in questa cartella (incolla l'indirizzo in Esplora file):

```
%APPDATA%\Godot\app_userdata\Pinball Studio\tavoli
```

## ❓ Se qualcosa non va

| Problema | Cosa fare |
|---|---|
| «PC protetto da Windows» | *Ulteriori informazioni* → *Esegui comunque* |
| Il gioco scatta | menu → *Grafica: Media* o *Bassa* |
| Non si sente nulla | menu → *Volume* |
| «Questo tavolo non si può giocare» | aprilo nell'editor: in basso a destra c'è l'elenco degli errori |
| «Lanciatore fuori dal tavolo» | scheda *Pezzi*: trascina il lanciatore dentro il contorno, oppure `Ctrl+Z` |
| La pallina non sale sulla rampa | abbassa i punti più alti o sposta l'ingresso sulla linea di tiro |
| Il gioco non si avvia | aggiorna i driver della scheda video (serve Vulkan) |

## 💻 Per chi sviluppa

Il gioco è scritto in GDScript con [Godot 4.7.2](https://godotengine.org/) (fisica Jolt a 480 Hz).

1. Scarica Godot 4.7.2 standard in `tools/godot/`, crea nella stessa cartella un file vuoto di nome `._sc_`
   e installa i template di esportazione Windows x86_64.
2. Esegui:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build-godot.ps1
```

Lo script lancia i test e crea `release/PinballStudio3D.exe`.

| Cartella | Contenuto |
|---|---|
| `godot/core` | regole, punteggio, missioni |
| `godot/parts` | un file per ogni pezzo del flipper |
| `godot/table` | formato dei tavoli e flipper inclusi |
| `godot/editor` | l'editor |
| `godot/themes` | materiali, sfondi, effetti grafici |
| `godot/tests` | test automatici |
| `scripts` | esportazione e generazione dei flipper a tema |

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
