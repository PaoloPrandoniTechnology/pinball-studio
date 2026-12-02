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
  const arrow = (x, z, angle, mission, color, radius = 0.09) => add('lamp', { x: r3(x), z, angle, radius, style: 'arrow', mission, color });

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
  for (let i = 0; i < 5; i++) add('lamp', { x: r3(C - 0.6 + i * 0.3), z: r3(2.35 + Math.abs(i - 2) * 0.12), radius: 0.075, color: i % 2 ? 'secondary' : 'primary', mission: '' });
  add('emblem', { x: C, z: 2.95, size: 1, shape: spec.emblem, color: spec.emblemColor ?? 'ink' });
  label(spec.title, C, 4.75, 0, 'accent');

  const motifs = spec.motifs.map(([type, x, z, radius, count, color, gap]) => ({ type, x, z, radius, count, color, ...(gap ? { gap } : {}) }));
  return {
    version: 4,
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

// Il flipper fatto in casa della foto (piano 54 x 108 cm): coclea al centro con la rampa a spirale che gira
// sopra la piattaforma in alto a sinistra, flipper alto a destra, kickback in cima alle corsie di fuga.
// Posizioni misurate sulla foto; le corsie a destra sono allargate quanto basta per la pallina.
function zioLivio() {
  const elements = [];
  let n = 0;
  const add = (type, props) => elements.push({ id: `${type}-${++n}`, type, ...props });
  const wall = (x1, z1, x2, z2, props = {}) => add('wall', { x1, z1, x2, z2, ...props });
  const post = (x, z, color) => add('post', { x, z, color });
  const lamp = (x, z, color, props = {}) => add('lamp', { x, z, radius: 0.08, style: 'insert', color, mission: '', ...props });
  const rubber = { material: 'rubber', color: 'accent' };
  const plastic = { material: 'plastic', color: 'rail' };
  const guide = { material: 'plastic', color: 'rail', thickness: 0.05 };
  // banco di bersagli a caduta con la sponda dietro (dietro c'è un'area chiusa)
  const bank = (x0, z0, x1, z1, count, group) => {
    const len = Math.hypot(x1 - x0, z1 - z0);
    const [dx, dz] = [(x1 - x0) / len, (z1 - z0) / len];
    const width = r3(len / count);
    const angle = r3((-Math.atan2(dz, dx) * 180) / Math.PI);
    for (let i = 0; i < count; i++) {
      const t = (i + 0.5) * width;
      add('target', { x: r3(x0 + dx * t), z: r3(z0 + dz * t), angle, width, drop: true, group, color: 'accent' });
    }
    // sponda 15 cm dietro, dalla parte opposta al giocatore
    const [nx, nz] = -dx < 0 ? [dz, -dx] : [-dz, dx];
    wall(r3(x0 + nx * 0.15), r3(z0 + nz * 0.15), r3(x1 + nx * 0.15), r3(z1 + nz * 0.15), plastic);
  };

  // corsia di lancio come negli altri tavoli
  add('plunger', { x: 2.43, z: 4.8 });
  add('gate', { x1: 2.16, z1: -2.4, x2: 2.7, z2: -2.85 });
  wall(2.16, -2.4, 2.16, 5.4);
  wall(2.16, 4.97, 2.7, 4.97);

  // flipper: i due in basso, poi quello alto a destra sotto le aste di legno
  add('flipper', { x: -0.83, z: 2.87, side: 'left' });
  add('flipper', { x: 1.05, z: 2.87, side: 'right' });
  add('flipper', { x: 1.97, z: -2.25, side: 'right', length: 0.66, angle: 10 });

  // imbuto sotto i flipper verso il ritorno della pallina
  wall(-2.7, 2.62, 0.11, 4.02, plastic);
  wall(2.12, 2.86, 0.11, 3.98, plastic);

  // fionde, guide di plexiglas delle corsie, kickback in cima alle corsie di fuga
  add('sling', { points: [[-1.74, 0.72], [-1.88, 1.6], [-1.29, 1.77]], color: 'rail' });
  add('sling', { points: [[1.38, 0.94], [1.44, 1.78], [0.88, 1.99]], color: 'rail' });
  wall(-2.29, 1.18, -2.27, 2.3, guide);
  wall(-2.27, 2.3, -0.93, 2.8, guide);
  wall(1.78, 1.23, 1.8, 2.3, guide);
  wall(1.8, 2.3, 1.15, 2.8, guide);
  add('kickback', { x: -2.47, z: 0.85, width: 0.28, color: 'secondary' });
  add('kickback', { x: 1.96, z: 0.85, width: 0.26, color: 'secondary' });
  add('rollover', { x: -2.47, z: 1.3, group: 'corsie', color: 'rail' });
  add('rollover', { x: -2.08, z: 1.27, group: 'corsie', color: 'rail' });
  lamp(-2.07, 1.71, 'secondary');
  lamp(-2.47, 1.75, 'primary');
  lamp(1.6, 2.12, 'secondary');
  lamp(1.96, 2.09, 'primary');

  // coclea: imbocco verso il giocatore, cima a 12,6 cm, rampa di filo che gira sopra la piattaforma
  add('lift', {
    x: 0.12, z: -2.19, angle: 0, top: 1.26, radius: 0.18, width: 0.4, style: 'wire', color: 'accent',
    path: [[-0.3, 1.1, -2.9], [-0.87, 0.98, -3.36], [-1.45, 0.88, -3.58], [-1.95, 0.8, -3.5], [-2.26, 0.73, -3.17],
      [-2.38, 0.67, -2.7], [-2.38, 0.61, -2.15], [-2.36, 0.55, -1.6], [-2.3, 0.49, -1.05], [-2.2, 0.43, -0.55],
      [-2.1, 0.4, -0.15]],
  });
  wall(0.33, -2.15, 0.47, -1.78, plastic);
  wall(0.33, -2.25, 0.33, -5.4, plastic);

  // bordo della piattaforma: paletti con gomme verdi e banco di tre bersagli fino alla coclea
  post(-2.59, -1.34, 'accent');
  wall(-2.7, -1.36, -1.47, -1.33, rubber);
  post(-1.47, -1.33, 'accent');
  wall(-1.47, -1.33, -1.19, -1.19, rubber);
  post(-1.19, -1.19, 'accent');
  wall(-1.19, -1.19, -0.66, -1.49, rubber);
  bank(-0.645, -1.495, -0.135, -1.585, 3, 'centro');
  wall(-0.12, -1.6, -0.09, -2.12, rubber);
  post(-0.4, -1.93, 'accent');
  post(-0.19, -1.84, 'accent');
  // sotto la piattaforma
  for (const [x, z] of [[-2.15, -1.8], [-1.7, -1.9], [-1.25, -2.0]]) lamp(x, z, 'primary', { state: 'blink' });
  post(-1.95, -2.66, 'accent');
  post(-0.75, -2.75, 'accent');
  add('label', { text: 'ZIO LIVIO', x: -1.3, z: -2.5, angle: 0, color: 'secondary', size: 0.22 });

  // arco di inserti verso la coclea e freccia del finale davanti all'imbocco
  for (const [x, z] of [[-0.9, -0.6], [-0.46, -0.85], [-0.04, -1.11]]) lamp(x, z, 'secondary', { mission: 'coclea' });
  lamp(-1.65, -0.67, 'primary', { state: 'blink' });
  add('lamp', { x: 0.12, z: -1.42, angle: 0, radius: 0.11, style: 'arrow', mission: 'finale', color: 'accent' });

  // in alto a destra: piastra con l'elastico su quattro paletti, tre bersagli davanti
  const plate = [[0.43, -5.12], [1.51, -5.14], [1.46, -4.4], [0.45, -4.39]];
  for (const [x, z] of plate) post(x, z, 'primary');
  wall(0.43, -5.12, 1.51, -5.14, rubber);
  wall(1.51, -5.14, 1.46, -4.4, rubber);
  wall(0.43, -5.12, 0.45, -4.39, rubber);
  wall(0.45, -4.39, 0.71, -4.42, rubber);
  wall(1.28, -4.42, 1.46, -4.4, rubber);
  bank(0.71, -4.42, 1.28, -4.42, 3, 'piastra');
  for (const [x, z] of [[0.63, -3.82], [1.04, -3.78], [1.48, -3.8]]) lamp(x, z, 'secondary', { mission: 'bersagli' });
  add('lamp', { x: 1.67, z: -3.83, radius: 0.07, style: 'bulb', color: 'accent', mission: '', flash: 'bank' });
  // paletti rossi con l'elastico che scende verso destra e asta di legno verso il flipper alto
  // (più a sinistra che nella foto: tra paletti e curva del mobile la pallina lanciata deve passare libera)
  post(1.65, -4.9, 'secondary');
  post(1.92, -4.87, 'secondary');
  post(2.13, -4.8, 'secondary');
  wall(1.51, -5.14, 1.65, -4.9, rubber);
  wall(1.65, -4.9, 1.92, -4.87, rubber);
  wall(1.92, -4.87, 2.13, -4.8, rubber);
  wall(2.025, -4.835, 1.85, -3.7, { material: 'wood', color: 'secondary' });

  add('label', { text: 'ZIO LIVIO', x: 0.11, z: 4.75, angle: 0, color: 'accent', size: 0.15 });

  return {
    version: 4,
    id: 'zio-livio',
    name: 'Zio Livio',
    glass: 1.6,
    outline: [[-2.7, 5.4], [-2.7, -5.4], [0.9, -5.4], [2.7, -5.4, 1], [2.7, -3.6], [2.7, 5.4]],
    theme: {
      title: 'ZIO LIVIO', subtitle: 'Fatto in casa, pezzo per pezzo', emblem: 'stella', background: 'sala',
      materials: { cabinet: 'legno', rails: 'cromo' },
      colors: { ...colors('#1ec8e8', '#ff7a1a', '#3fd46a', '#d9bc8c', '#c49f6c', '#120e0a', '#3b2d1f', '#ffd27a'), rail: '#eef2f4' },
      texts: { bank: 'BERSAGLI GIÙ', wizard: 'TUTTI IN COCLEA!', mission_done: 'FATTO!' },
    },
    art: { motifs: [], blocks: false },
    missions: [
      { id: 'coclea', name: 'Coclea', hint: 'Manda la pallina nella coclea al centro', event: 'lift', easy: 2, classic: 3 },
      { id: 'bersagli', name: 'Bersagli', hint: 'Abbatti un banco di bersagli', event: 'bank', easy: 1, classic: 2 },
    ],
    finale: { name: 'Gran giro', hint: 'La coclea gira per tutti: centra l’imbocco!', event: 'lift', balls: 3 },
    elements,
  };
}

const folder = path.join(__dirname, '..', 'godot', 'table', 'tables');
for (const spec of PRESETS) {
  const table = build(spec);
  fs.writeFileSync(path.join(folder, `${spec.id}.json`), JSON.stringify(table, null, 1));
  console.log(spec.id, table.elements.length, 'elementi,', spec.shape);
}
const zio = zioLivio();
fs.writeFileSync(path.join(folder, `${zio.id}.json`), JSON.stringify(zio, null, 1));
console.log(zio.id, zio.elements.length, 'elementi, dalla foto');
