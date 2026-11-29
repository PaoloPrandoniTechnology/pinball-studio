// Genera i flipper a tema inclusi nel gioco (godot/table/tables/*.json), tranne ragno.json.
// Uso: node scripts/make-presets.cjs
// La parte bassa e le rampe usano le posizioni misurate sui tiri dei flipper: spostandole, rimisurare.
const fs = require('fs');
const path = require('path');

const C = -0.275; // asse di simmetria del campo (a destra c'è la corsia di lancio)
const r3 = (v) => +v.toFixed(3);
const mx = (x) => r3(2 * C - x);

const SHAPES = {
  tonda: () => {
    const out = [[-2.7, 5.4], [-2.7, -2.7]];
    for (let i = 1; i < 24; i++) {
      const a = Math.PI + (Math.PI * i) / 24;
      out.push([r3(2.7 * Math.cos(a)), r3(-2.7 + 2.7 * Math.sin(a))]);
    }
    return [...out, [2.7, -2.7], [2.7, 5.4]];
  },
  squadrata: () => [[-2.7, 5.4], [-2.7, -2.7], [-2.7, -5.4, 1], [2.7, -5.4, 1], [2.7, -2.7], [2.7, 5.4]],
  gotica: () => [[-2.7, 5.4], [-2.7, -2.7], [-2.7, -4.5, 1], [-1.1, -5.15, 1], [0, -5.85], [1.1, -5.15, 1], [2.7, -4.5, 1], [2.7, -2.7], [2.7, 5.4]],
  smussata: () => [[-2.7, 5.4], [-2.7, -2.7], [-2.7, -4.1], [-1.55, -5.4], [1.55, -5.4], [2.7, -4.1], [2.7, -2.7], [2.7, 5.4]],
  doppia: () => [[-2.7, 5.4], [-2.7, -2.7], [-2.7, -4.3, 1], [-1.45, -5.9, 1], [0, -4.8, 1], [1.45, -5.9, 1], [2.7, -4.3, 1], [2.7, -2.7], [2.7, 5.4]],
};

const RIGHT_RAMP = [[1.1, 0, 0.85], [1.26, 0.12, 0.1], [1.31, 0.32, -0.75], [1.33, 0.48, -1.6], [1.58, 0.53, -2.12],
  [1.83, 0.5, -1.55], [1.86, 0.46, -0.45], [1.76, 0.43, 0.65], [1.57, 0.4, 1.65], [1.38, 0.37, 2.35]];

function build(spec) {
  const elements = [];
  let n = 0;
  const add = (type, props) => elements.push({ id: `${type}-${++n}`, type, ...props });
  const wall = (x1, z1, x2, z2, props = {}) => add('wall', { x1, z1, x2, z2, ...props });
  const label = (text, x, z, angle, color, size = 0.15) => add('label', { text: text.toUpperCase(), x: r3(x), z, angle, color, size });
  const arrow = (x, z, angle, mission, color, radius = 0.09) => add('lamp', { x: r3(x), z, angle, radius, arrow: true, mission, color });

  // corsia di lancio e parte bassa, uguali per tutti
  add('plunger', { x: 2.43, z: 4.8 });
  wall(2.16, -2.4, 2.16, 5.4);
  wall(2.16, 4.97, 2.7, 4.97);
  add('gate', { x1: 2.16, z1: -2.4, x2: 2.7, z2: -2.85 });
  wall(-2.7, -1.95, -2.28, -1.5, { color: 'secondary' });
  add('flipper', { x: r3(C - 0.95), z: 4.2, side: 'left' });
  add('flipper', { x: r3(C + 0.95), z: 4.2, side: 'right' });
  for (const m of [(x) => x, mx]) {
    wall(m(-2.15), 2.7, m(-2.15), 3.65);
    wall(m(-2.15), 3.65, m(-1.3), 4.17);
    add('sling', { points: [[m(-1.72), 2.55], [m(-1.72), 3.25], [m(-1.25), 3.58]], color: 'accent' });
    add('rollover', { x: m(-1.94), z: 3.1, group: 'inlane', color: 'accent' });
    wall(m(-2.7), 2.3, m(-2.17), 2.68, { only: 'facile', color: 'accent' });
  }

  for (const [x, z, color] of spec.bumpers) add('bumper', { x, z, radius: 0.31, color });

  const lanes = spec.lanes === 4 ? [-1.14, -0.56, 0.01, 0.59] : [-0.85, C, 0.3];
  for (const x of lanes) add('rollover', { x: r3(x), z: -3.7, group: 'alto', color: 'accent' });
  const gaps = spec.lanes === 4 ? [-1.43, -0.85, -0.275, 0.3, 0.88] : [-1.14, -0.56, 0.01, 0.59];
  for (const x of gaps) wall(x, -3.95, x, -3.45, { height: 0.22 });

  if (spec.banks === 'centro') {
    for (let i = 0; i < 3; i++) {
      add('target', { x: r3(-1.0 + i * 0.22), z: r3(-0.45 - i * 0.07), angle: 18, width: 0.22, drop: true, group: 'ovest', color: 'accent' });
      add('target', { x: mx(-1.0 + i * 0.22), z: r3(-0.45 - i * 0.07), angle: -18, width: 0.22, drop: true, group: 'est', color: 'accent' });
    }
  } else {
    for (let i = 0; i < 4; i++) add('target', { x: r3(C - 0.39 + i * 0.26), z: -0.45, angle: 0, width: 0.24, drop: true, group: 'muro', color: 'accent' });
  }

  // rampe; dove ne manca una, il tiro pieno trova una girandola e un bersaglio
  for (const side of ['sinistra', 'destra']) {
    const m = side === 'sinistra' ? mx : (x) => x;
    const dir = side === 'sinistra' ? 1 : -1;
    if (spec.ramps.includes(side)) {
      add('ramp', { path: RIGHT_RAMP.map(([x, y, z]) => [m(x), y, z]), width: 0.5, mouth: 0.82, color: side === 'sinistra' ? 'primary' : 'secondary' });
      for (let i = 0; i < 3; i++) arrow(m(0.57 + i * 0.17), r3(1.75 - i * 0.34), dir * 26 * 1, spec.rampMission, side === 'sinistra' ? 'primary' : 'secondary', 0.08);
      if (spec.rampLabel) label(spec.rampLabel, m(0.55), 2.15, dir * 26, side === 'sinistra' ? 'primary' : 'secondary');
    } else {
      // se qui c'è la buca, il tiro deve arrivarci libero
      if (spec.kicker !== side) add('spinner', { x: m(1.3), z: -0.15, angle: dir * 22, width: 0.5, color: 'accent' });
      add('target', { x: m(1.66), z: -1.7, angle: dir * 32, width: 0.42, drop: false, group: '', color: 'primary' });
    }
  }

  const spot = { centro: [C, -0.98, -68], alto: [C, -3.05, 100], destra: [1.28, -0.6, 150], sinistra: [mx(1.28), -0.6, 30] }[spec.kicker];
  add('kicker', { x: r3(spot[0]), z: spot[1], eject: spot[2], power: 7.5, color: 'accent' });
  arrow(spot[0], r3(spot[1] + (spec.kicker === 'centro' ? 1.33 : 0.55)), 0, 'finale', 'secondary', 0.12);
  add('spinner', { x: -2.38, z: -3.0, angle: -14, width: 0.5, color: 'accent' });
  if (spec.magnet) add('magnet', { x: C, z: 1.05 });

  if (spec.banks === 'centro') {
    for (const [x, a] of [[-0.74, -18], [0.19, 18]]) arrow(x, -0.05, a, spec.bankMission ?? '', 'accent', 0.1);
  } else arrow(C - 0.6, 0.0, -30, spec.bankMission ?? '', 'accent', 0.1);
  if (spec.bankLabel) label(spec.bankLabel, C, 0.22, 0, 'accent');
  for (let i = 0; i < 5; i++) add('lamp', { x: r3(C - 0.6 + i * 0.3), z: r3(2.35 + Math.abs(i - 2) * 0.12), radius: 0.075, arrow: false, color: i % 2 ? 'secondary' : 'primary', mission: '' });
  add('emblem', { x: C, z: 2.95, size: 1, shape: spec.emblem, color: spec.emblemColor ?? 'ink' });
  label(spec.title, C, 4.75, 0, 'accent');

  const motifs = spec.motifs.map(([type, x, z, radius, count, color, gap]) => ({ type, x, z, radius, count, color, ...(gap ? { gap } : {}) }));
  return {
    version: 3,
    id: spec.id,
    name: spec.name,
    outline: SHAPES[spec.shape](),
    theme: {
      title: spec.title, subtitle: spec.subtitle, emblem: spec.emblem, background: spec.background,
      materials: { cabinet: spec.cabinet, ...(spec.rails ? { rails: spec.rails } : {}) },
      colors: spec.colors, texts: spec.texts,
    },
    art: { motifs, blocks: false },
    missions: spec.missions.map(([id, name, hint, event, easy, classic]) => ({ id, name, hint, event, easy, classic })),
    finale: { name: spec.finale[0], hint: spec.finale[1], event: 'kicker', balls: spec.finale[2] ?? 3 },
    elements,
  };
}

const colors = (primary, secondary, accent, floor_a, floor_b, sky, horizon, window) =>
  ({ primary, secondary, accent, floor_a, floor_b, sky, horizon, window, rail: '#c9d4e6', ink: '#0a0a12' });

const PRESETS = [
  {
    id: 'castello', name: 'Assedio al Castello', title: 'ASSEDIO', subtitle: 'Il castello deve cadere',
    shape: 'gotica', emblem: 'corona', emblemColor: 'accent', background: 'bosco', cabinet: 'legno', rails: 'oro',
    colors: colors('#c62828', '#2e7d4f', '#ffca3a', '#18301f', '#4a2414', '#0a140d', '#2c3b22', '#ffd27a'),
    bumpers: [[-0.9, -2.5, 'primary'], [0.35, -2.5, 'primary'], [C, -1.65, 'accent']],
    lanes: 3, banks: 'centro', ramps: ['sinistra', 'destra'], kicker: 'centro', magnet: false,
    rampMission: 'torri', bankMission: 'mura', rampLabel: 'Torri', bankLabel: 'Mura',
    motifs: [['rays', C, 2.7, 2.6, 16, 'primary'], ['ring', C, -2.15, 1.2, 1, 'accent'], ['rays', C, -4.6, 2.2, 22, 'accent']],
    missions: [['mura', 'Mura', 'Abbatti le mura: i bersagli al centro', 'bank', 1, 2], ['torri', 'Torri', 'Scala le torri: tira nelle rampe', 'ramp', 2, 3]],
    finale: ['Conquista', 'Il ponte è calato: entra nella buca!', 3],
    texts: { ramp: 'ALL’ASSALTO!', bank: 'MURA ABBATTUTE', wizard: 'IL CASTELLO È TUO!', magnet: 'CATTURATO!' },
  },
  {
    id: 'marte', name: 'Invasione da Marte', title: 'INVASIONE', subtitle: 'Arrivano da Marte',
    shape: 'doppia', emblem: 'disco', emblemColor: 'primary', background: 'spazio', cabinet: 'nero', rails: 'cromo',
    colors: colors('#37e85a', '#e0393e', '#7df9ff', '#071426', '#2a0a2e', '#02030a', '#1a1038', '#9dffb0'),
    bumpers: [[-1.05, -2.35, 'primary'], [0.5, -2.35, 'primary'], [C, -2.75, 'accent'], [C, -1.75, 'secondary']],
    lanes: 3, banks: 'muro', ramps: ['sinistra', 'destra'], kicker: 'centro', magnet: true,
    rampMission: 'fuga', bankMission: 'scudo', rampLabel: 'Evacua', bankLabel: 'Scudo',
    motifs: [['ring', C, -2.25, 1.25, 1, 'primary'], ['ring', C, -2.25, 1.55, 1, 'accent'], ['ring', C, 1.05, 0.85, 1, 'secondary'], ['rays', C, 1.05, 3.4, 30, 'accent']],
    missions: [['dischi', 'Dischi', 'Abbatti i dischi volanti: colpisci i bumper', 'bumper', 12, 25], ['fuga', 'Evacuazione', 'Metti in salvo la gente: rampe!', 'ramp', 2, 3], ['scudo', 'Scudo', 'Rompi lo scudo: abbatti il muro di bersagli', 'bank', 1, 2]],
    finale: ['Nave madre', 'La nave madre è scoperta: colpisci la buca!', 4],
    texts: { ramp: 'IN SALVO!', bank: 'SCUDO DISTRUTTO', wizard: 'ATTACCO FINALE!', magnet: 'RAGGIO TRAENTE!' },
  },
  {
    id: 'villa', name: 'La Villa degli Spettri', title: 'LA VILLA', subtitle: 'Nessuno ne esce uguale',
    shape: 'gotica', emblem: 'teschio', emblemColor: 'rail', background: 'nero', cabinet: 'legno', rails: 'spazzolato',
    colors: colors('#8e44ff', '#37d67a', '#ffd166', '#150a2a', '#24102c', '#050309', '#1d0f33', '#b7ffcb'),
    bumpers: [[-1.0, -2.45, 'secondary'], [0.45, -2.45, 'secondary'], [C, -1.7, 'primary']],
    lanes: 3, banks: 'centro', ramps: ['sinistra'], kicker: 'destra', magnet: true,
    rampMission: '', bankMission: 'cripta', rampLabel: 'Soffitta', bankLabel: 'Cripta',
    motifs: [['web', -2.4, -4.2, 1.8, 14, 'rail', 0.26], ['web', 2.0, 4.8, 1.9, 14, 'rail', 0.28], ['rays', C, 1.05, 2.2, 14, 'primary'], ['ring', C, -2.15, 1.15, 1, 'secondary']],
    missions: [['spiriti', 'Spiriti', 'Evoca gli spiriti: porta la pallina sul magnete', 'magnet', 2, 4], ['cripta', 'Cripta', 'Apri la cripta: abbatti i bersagli', 'bank', 1, 2]],
    finale: ['Seduta spiritica', 'Gli spiriti attendono nella buca a destra', 3],
    texts: { ramp: 'BUUU!', bank: 'LA CRIPTA SI APRE', wizard: 'SONO TUTTI QUI!', magnet: 'POSSEDUTA!' },
  },
  {
    id: 'orologio', name: "Oltre l'Orologio", title: 'OLTRE IL TEMPO', subtitle: 'La mezzanotte non arriva mai',
    shape: 'squadrata', emblem: 'orologio', emblemColor: 'accent', background: 'sala', cabinet: 'vernice', rails: 'cromo',
    colors: colors('#0f8b8d', '#f2a007', '#ffe8a3', '#06222b', '#2b1a06', '#06121a', '#143340', '#ffd27a'),
    bumpers: [[-1.25, -2.3, 'primary'], [0.7, -2.3, 'secondary']],
    lanes: 4, banks: 'centro', ramps: ['sinistra', 'destra'], kicker: 'centro', magnet: true,
    rampMission: 'portali', bankMission: '', rampLabel: 'Portali', bankLabel: 'Ingranaggi',
    motifs: [['ring', C, -2.3, 0.9, 1, 'accent'], ['ring', C, -2.3, 1.45, 1, 'secondary'], ['rays', C, -2.3, 3.6, 12, 'primary'], ['rays', C, 2.95, 1.8, 36, 'secondary']],
    missions: [['carica', 'Carica', 'Carica l’orologio: fai girare le girandole', 'spinner', 8, 20], ['portali', 'Portali', 'Attraversa i portali: rampe!', 'ramp', 2, 3]],
    finale: ['Mezzanotte', 'È mezzanotte: la pallina nella buca!', 3],
    texts: { ramp: 'NEL FUTURO!', bank: 'INGRANAGGI A POSTO', wizard: 'DODICI RINTOCCHI!', magnet: 'TEMPO FERMO!' },
  },
  {
    id: 'tempio', name: 'Il Tempio Perduto', title: 'IL TEMPIO', subtitle: 'Il tesoro è sorvegliato',
    shape: 'smussata', emblem: 'gemma', emblemColor: 'secondary', background: 'bosco', cabinet: 'legno', rails: 'oro',
    colors: colors('#d9822b', '#20c997', '#ffe066', '#2b1d0a', '#143023', '#0b100a', '#3a2e16', '#ffd27a'),
    bumpers: [[-0.95, -2.55, 'primary'], [0.4, -2.55, 'primary'], [C, -1.75, 'secondary']],
    lanes: 4, banks: 'centro', ramps: ['destra'], kicker: 'sinistra', magnet: false,
    rampMission: 'ponte', bankMission: 'idoli', rampLabel: 'Ponte', bankLabel: 'Idoli',
    motifs: [['rays', C, -4.4, 3.2, 18, 'accent'], ['ring', C, 2.95, 1.0, 1, 'accent'], ['ring', C, 2.95, 1.3, 1, 'primary'], ['ring', C, -2.2, 1.2, 1, 'secondary']],
    missions: [['idoli', 'Idoli', 'Recupera gli idoli: abbatti i bersagli', 'bank', 2, 3], ['ponte', 'Ponte', 'Attraversa il ponte: la rampa a destra', 'ramp', 2, 3], ['lucerne', 'Lucerne', 'Accendi tutte le corsie in alto', 'lanes', 1, 2]],
    finale: ['Camera del tesoro', 'La camera è aperta: buca a sinistra!', 4],
    texts: { ramp: 'PASSATO!', bank: 'IDOLO PRESO', wizard: 'IL TESORO!', magnet: 'TRAPPOLA!' },
  },
  {
    id: 'rapide', name: 'Rapide Selvagge', title: 'RAPIDE', subtitle: 'Reggiti forte',
    shape: 'tonda', emblem: 'onda', emblemColor: 'rail', background: 'acqua', cabinet: 'metallo', rails: 'cromo',
    colors: colors('#00a6fb', '#06d6a0', '#ffbe0b', '#032b44', '#05413a', '#041420', '#0f4b63', '#bfefff'),
    bumpers: [[-1.15, -2.5, 'secondary'], [C, -2.0, 'primary'], [0.6, -2.5, 'secondary']],
    lanes: 3, banks: 'muro', ramps: ['sinistra', 'destra'], kicker: 'alto', magnet: true,
    rampMission: 'discesa', bankMission: '', rampLabel: 'Rapida', bankLabel: 'Tronchi',
    motifs: [['ring', C, 1.05, 0.8, 1, 'rail'], ['ring', C, 1.05, 1.2, 1, 'primary'], ['ring', C, 1.05, 1.6, 1, 'secondary'], ['web', C, -2.3, 2.8, 10, 'rail', 0.5]],
    missions: [['discesa', 'Discesa', 'Scendi le rapide: tira nelle rampe', 'ramp', 3, 5], ['remi', 'Remi', 'Gira i remi: colpisci le girandole', 'spinner', 5, 15]],
    finale: ['La cascata', 'La cascata ti aspetta: buca in alto!', 3],
    texts: { ramp: 'SPLASH!', bank: 'TRONCHI SGOMBERATI', wizard: 'GIÙ DALLA CASCATA!', magnet: 'NEL GORGO!' },
  },
  {
    id: 'circo', name: 'Gran Circo Elettrico', title: 'GRAN CIRCO', subtitle: 'Venghino, signori!',
    shape: 'squadrata', emblem: 'stella', emblemColor: 'accent', background: 'sala', cabinet: 'vernice', rails: 'oro',
    colors: colors('#e5133a', '#2358ff', '#ffe14d', '#3a0614', '#0a1450', '#10040a', '#3a0e2a', '#ffe14d'),
    bumpers: [[-1.2, -2.55, 'primary'], [0.65, -2.55, 'secondary'], [-0.75, -1.7, 'accent'], [0.2, -1.7, 'accent']],
    lanes: 4, banks: 'muro', ramps: ['sinistra', 'destra'], kicker: 'alto', magnet: false,
    rampMission: 'trapezio', bankMission: 'birilli', rampLabel: 'Trapezio', bankLabel: 'Birilli',
    motifs: [['rays', C, -2.1, 4.0, 24, 'accent'], ['rays', C, 2.95, 2.4, 20, 'primary'], ['ring', C, -2.1, 1.35, 1, 'rail']],
    missions: [['giocolieri', 'Giocolieri', 'Numero dei giocolieri: bumper!', 'bumper', 15, 30], ['trapezio', 'Trapezio', 'Al trapezio: tira nelle rampe', 'ramp', 2, 3], ['birilli', 'Birilli', 'Abbatti tutti i birilli', 'bank', 1, 2]],
    finale: ['Uomo cannone', 'Carica il cannone: buca in alto!', 5],
    texts: { ramp: 'OPLÀ!', bank: 'STRIKE!', wizard: 'BOOOM!', magnet: 'MAGIA!' },
  },
  {
    id: 'abisso', name: 'La Laguna del Mostro', title: 'LA LAGUNA', subtitle: 'Qualcosa si muove sul fondo',
    shape: 'doppia', emblem: 'luna', emblemColor: 'accent', background: 'acqua', cabinet: 'nero', rails: 'spazzolato',
    colors: colors('#2fbf71', '#ff6b35', '#d9f99d', '#04231a', '#101a33', '#020b0a', '#0d3328', '#d9f99d'),
    bumpers: [[-1.05, -2.5, 'primary'], [0.5, -2.5, 'primary'], [C, -1.7, 'secondary']],
    lanes: 3, banks: 'centro', ramps: ['destra'], kicker: 'sinistra', magnet: true,
    rampMission: 'molo', bankMission: 'reti', rampLabel: 'Molo', bankLabel: 'Reti',
    motifs: [['ring', C, 2.95, 1.1, 1, 'secondary'], ['web', C, 1.05, 1.9, 18, 'primary', 0.3], ['ring', -1.8, -3.9, 0.7, 1, 'accent'], ['rays', C, -2.1, 2.8, 16, 'primary']],
    missions: [['reti', 'Reti', 'Cala le reti: abbatti i bersagli', 'bank', 1, 2], ['molo', 'Molo', 'Scappa sul molo: rampa a destra', 'ramp', 2, 3], ['boe', 'Boe', 'Accendi le boe: corsie in alto', 'lanes', 1, 2]],
    finale: ['Il mostro', 'Eccolo! Colpisci la buca a sinistra', 3],
    texts: { ramp: 'IN FUGA!', bank: 'PRESO NELLA RETE', wizard: 'IL MOSTRO EMERGE!', magnet: 'TI HA AFFERRATO!' },
  },
];

const folder = path.join(__dirname, '..', 'godot', 'table', 'tables');
for (const spec of PRESETS) {
  const table = build(spec);
  fs.writeFileSync(path.join(folder, `${spec.id}.json`), JSON.stringify(table, null, 1));
  console.log(spec.id, table.elements.length, 'elementi,', spec.shape);
}
