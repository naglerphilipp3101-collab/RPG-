
// ---------- Städte planen ----------
// Organische Stadtpläne aus den Vorlagen des Gebäude-Baukastens (godot/data/gebaeude/*.json).
// Regel von Philipp (30.11.): Werkhöfe, Stadtlager und Auktionshaus sitzen als Kern um den Marktplatz,
// alles andere wächst organisch drumherum. Hauptstraßen sind die Landstraßen/Wege, die in die Stadt führen.
// Alle Maße in Metern, x/z wie in Godot (Weltmitte = 0, +z = Süden). Gebäude: Ursprung = Ecke der Vorlage,
// dreh = Grad um y (Godot rotation_degrees.y), Vorderseite der Vorlage = lokales +z zeigt zur Straße.

// Grundriss je Vorlage [x0, x1, z0, z1] einschließlich Dachtraufen, Vordächern und Terrassen, gemessen an den Vorlagen
// (Stand 03.12.: Stadthäuser 8 × 8 bis 12 × 8 m, Stockwerke 3 m; die kleinen Dorfhäuser stehen nicht mehr in Städten)
const STADT_VORLAGEN = {
  stadt_marktplatz: { r: [0, 12.4, -12, 0], name: "Markt" },
  stadt_auktionshaus: { r: [-1.3, 8.6, -8.5, 1.1], name: "Auktionshaus", kern: 1 },
  stadt_lager: { r: [-0.8, 9.1, -8.5, 1.1], name: "Lager", kern: 1 },
  stadt_werkhof_schmiede: { r: [-0.8, 11.1, -8.5, 0.5], name: "Schmiede", kern: 1 },
  stadt_werkhof_holz: { r: [-0.6, 9.1, -8.5, 0.5], name: "Holz", kern: 1 },
  stadt_werkhof_gerberei: { r: [-0.6, 8.6, -8.5, 1.5], name: "Gerberei", kern: 1 },
  stadt_werkhof_weberei: { r: [-0.6, 8.6, -8.5, 1.5], name: "Weberei", kern: 1 },
  stadt_werkhof_steinmetz: { r: [-0.6, 9.8, -8.5, 0.5], name: "Steinmetz", kern: 1 },
  stadt_werkhof_juwelier: { r: [-0.6, 8.6, -8.5, 0.5], name: "Juwelier", kern: 1 },
  stadt_werkhof_sanktum: { r: [-1.6, 8.6, -8.5, 1.6], name: "Sanktum", kern: 1 },
  stadt_rathaus: { r: [-0.6, 12.6, -8.5, 2.5], name: "Rathaus", amt: 1 },
  stadt_fraktionshaus: { r: [-0.6, 10.7, -8.5, 1.2], name: "Fraktionshaus", amt: 1 },
  stadt_gasthaus: { r: [-0.6, 10.6, -8.5, 2], name: "Gasthaus", amt: 1 },
  stadt_aufgabentafel: { r: [0, 2.4, -2.4, -0.2], name: "Aufgaben", amt: 1 },
  stadt_schrein: { r: [0, 6.3, -6, 0], name: "Schrein", amt: 1 },
  stadt_wache: { r: [-1, 9.3, -8.5, 1.3], name: "Wache", amt: 1 },
  stadt_wohnhaus_1: { r: [-0.6, 8.8, -8.5, 0.9], name: "Wohnhaus" },
  stadt_wohnhaus_2: { r: [-0.6, 8.8, -8.5, 0.9], name: "Wohnhaus" },
  stadt_wohnhaus_3: { r: [-0.6, 10.8, -8.5, 2], name: "Wohnhaus" },
  stadt_wohnhaus_4: { r: [-0.6, 12.8, -8.5, 0.9], name: "Wohnhaus" },
  stadt_wohnhaus_5: { r: [-0.6, 10.8, -8.5, 0.9], name: "Wohnhaus" },
  stadt_wohnhaus_6: { r: [-0.6, 12.6, -8.5, 0.6], name: "Wohnhaus" },
  stadt_wohnhaus_7: { r: [-0.6, 12.6, -8.5, 0.6], name: "Wohnhaus" },
  stadt_wohnhaus_8: { r: [-0.6, 10.6, -8.5, 0.6], name: "Wohnhaus" },
};
// Math.hypot rechnet je nach JIT-Stufe minimal anders, das würde Pläne derselben Variante verändern
const hyp = (a, b) => Math.sqrt(a * a + b * b);
const STADT_KERN = ["stadt_werkhof_schmiede", "stadt_werkhof_holz", "stadt_werkhof_gerberei", "stadt_werkhof_weberei", "stadt_werkhof_steinmetz", "stadt_werkhof_juwelier", "stadt_werkhof_sanktum"];
const STADT_FUELLER_INNEN = ["stadt_wohnhaus_1", "stadt_wohnhaus_2", "stadt_wohnhaus_4", "stadt_wohnhaus_5", "stadt_wohnhaus_6", "stadt_wohnhaus_7", "stadt_wohnhaus_8"];
const STADT_FUELLER_AUSSEN = ["stadt_wohnhaus_1", "stadt_wohnhaus_2", "stadt_wohnhaus_3", "stadt_wohnhaus_5", "stadt_wohnhaus_6", "stadt_wohnhaus_7", "stadt_wohnhaus_8"];

// welt = { H, N, zelle, nass (Uint8Array N*N oder null), wege (interne Liste, Zellen), seed }
function stadtPlanen(m, welt) {
  const { H, N, zelle } = welt, halb = N * zelle / 2;
  const R = m.radius || 120;
  const cx = m.x * zelle - halb, cz = m.y * zelle - halb;
  const rnd = mulberry32(((welt.seed || 1) * 31 + Math.round(m.x) * 7919 + Math.round(m.y) * 104729 + (m.variante || 0) * 1009) >>> 0);
  const zw = (a, b) => a + (b - a) * rnd();
  const nz = makeNoise(((welt.seed || 1) * 17 + Math.round(m.x) * 31 + Math.round(m.y) + (m.variante || 0) * 7) >>> 0);
  const hoehe = (x, z) => hoeheBilinear(H, N, (x + halb) / zelle, (z + halb) / zelle);
  const nassBei = (x, z) => {
    const i = Math.floor((z + halb) / zelle) * N + Math.floor((x + halb) / zelle);
    return (welt.nass && welt.nass[i]) || hoehe(x, z) < 0.6;
  };
  // Belegungsraster 1 m um die Stadtmitte: 0 frei, 1 gesperrt, 2 Straße, 3 Platz, 4 Gebäude, 5 Abstand
  const G = Math.ceil(2 * R + 24), g0x = cx - G / 2, g0z = cz - G / 2;
  const B = new Uint8Array(G * G), EIG = new Int16Array(G * G).fill(-1);   // EIG = Nummer der Straße je Zelle
  const zelleBei = (x, z) => { const i = Math.floor(x - g0x), j = Math.floor(z - g0z); return i < 0 || j < 0 || i >= G || j >= G ? -1 : j * G + i; };
  const wertBei = (x, z) => { const k = zelleBei(x, z); return k < 0 ? 1 : B[k]; };
  for (let j = 0; j < G; j++) for (let i = 0; i < G; i++) {
    const x = g0x + i + 0.5, z = g0z + j + 0.5;
    if (hyp(x - cx, z - cz) > R) { B[j * G + i] = 1; continue; }
    if (((i | j) & 1) === 0) {
      const st = hyp(hoehe(x + 2, z) - hoehe(x - 2, z), hoehe(x, z + 2) - hoehe(x, z - 2)) / 4;
      if (st > 0.4 || nassBei(x, z)) { B[j * G + i] = 1; if (i + 1 < G) B[j * G + i + 1] = 1; if (j + 1 < G) { B[(j + 1) * G + i] = 1; if (i + 1 < G) B[(j + 1) * G + i + 1] = 1; } }
    }
  }
  const dMitte = (x, z) => hyp(x - cx, z - cz);
  const strassen = [], gebaeude = [], tore = [];
  const streifen = (a, b, hb, wert, nurFrei = true) => {
    const minx = Math.floor(Math.min(a[0], b[0]) - hb - 1), maxx = Math.ceil(Math.max(a[0], b[0]) + hb + 1);
    const minz = Math.floor(Math.min(a[1], b[1]) - hb - 1), maxz = Math.ceil(Math.max(a[1], b[1]) + hb + 1);
    const dx = b[0] - a[0], dz = b[1] - a[1], LL = dx * dx + dz * dz || 1;
    for (let z = minz; z <= maxz; z++) for (let x = minx; x <= maxx; x++) {
      const px = x + 0.5, pz = z + 0.5;
      let t = ((px - a[0]) * dx + (pz - a[1]) * dz) / LL; t = Math.max(0, Math.min(1, t));
      if (hyp(px - a[0] - t * dx, pz - a[1] - t * dz) > hb) continue;
      const k = zelleBei(px, pz); if (k < 0) continue;
      if (!nurFrei || B[k] === 0 || B[k] === 5) B[k] = wert;
      if (wert === 2) EIG[k] = strassen.length;
    }
  };
  const strasseEintragen = (s) => { if (!s.vonWeg && s.punkte.length > 3) s.punkte = neuAbtasten(chaikin(chaikin(s.punkte)), 2);   // Knicke glätten
    for (let k = 1; k < s.punkte.length; k++) if (!(s.bruecke && s.bruecke[k])) streifen(s.punkte[k - 1], s.punkte[k], s.breite / 2 + 0.3, 2); strassen.push(s); };
  const laenge = (p) => { let l = 0; for (let k = 1; k < p.length; k++) l += hyp(p[k][0] - p[k - 1][0], p[k][1] - p[k - 1][1]); return l; };
  const neuAbtasten = (p, schritt) => {
    const o = [p[0]];
    let rest = 0;
    for (let k = 1; k < p.length; k++) {
      const [x0, z0] = p[k - 1], [x1, z1] = p[k], L = hyp(x1 - x0, z1 - z0);
      let t = schritt - rest;
      while (t <= L) { o.push([x0 + (x1 - x0) * t / L, z0 + (z1 - z0) * t / L]); t += schritt; }
      rest = L - (t - schritt);
    }
    const e = p[p.length - 1]; if (hyp(e[0] - o[o.length - 1][0], e[1] - o[o.length - 1][1]) > 0.5) o.push(e);
    return o;
  };

  // 1. Hauptstraßen: die Teile der Landstraßen und Wege innerhalb des Stadtkreises
  for (const w of welt.wege || []) {
    let lauf = null;
    const fertig = () => {
      if (lauf && lauf.punkte.length > 1 && laenge(lauf.punkte) >= 12) {
        lauf.punkte = neuAbtasten(lauf.punkte, 2);
        lauf.bruecke = null;
        strasseEintragen(lauf);
        for (const e of [lauf.punkte[0], lauf.punkte[lauf.punkte.length - 1]]) if (dMitte(e[0], e[1]) > R - 8 && !tore.some((t) => hyp(t[0] - e[0], t[1] - e[1]) < 15)) tore.push(e);
      }
      lauf = null;
    };
    for (let k = 0; k < w.punkte.length; k++) {
      const x = w.punkte[k][0] * zelle - halb, z = w.punkte[k][1] * zelle - halb;
      const drin = dMitte(x, z) <= R + 2 && !(w.bruecke && w.bruecke[k]);
      if (drin) { if (!lauf) lauf = { art: "haupt", vonWeg: 1, breite: Math.max(5, (w.breite || 3) + 2), punkte: [] }; lauf.punkte.push([x, z]); }
      else fertig();
    }
    fertig();
  }
  // Gewundener Weg von a in Richtung w (Bogenmaß), endet an Gesperrtem oder am Rand
  const ziehen = (a, w, maxL, r, wackel = 0.35, schritt = 3) => {
    const p = [a.slice()]; let x = a[0], z = a[1], richtung = w;
    for (let l = 0; l < maxL; l += schritt) {
      richtung += (rnd() - 0.5) * wackel;
      const nx = x + Math.cos(richtung) * schritt, nzz = z + Math.sin(richtung) * schritt;
      if (dMitte(nx, nzz) > r || wertBei(nx, nzz) === 1) break;
      x = nx; z = nzz; p.push([x, z]);
    }
    return p;
  };
  if (!strassen.length) {
    const w0 = rnd() * Math.PI * 2;
    for (const w of [w0, w0 + Math.PI]) {
      const p = ziehen([cx, cz], w, R, R - 1, 0.25, 2);
      if (p.length > 3) { strasseEintragen({ art: "haupt", breite: 5, punkte: p }); tore.push(p[p.length - 1]); }
    }
  } else if (tore.length < 2) {
    // nur ein Zugang: eine zweite Hauptstraße auf die Gegenseite, damit die Stadt nicht in einer Sackgasse endet
    const t = tore[0] || [cx + R, cz];
    const p = ziehen([cx, cz], Math.atan2(cz - t[1], cx - t[0]), R, R - 1, 0.25, 2);
    if (p.length > 5) strasseEintragen({ art: "haupt", breite: 5, punkte: p });
  }

  // 2. Marktplatz in der Mitte: unregelmäßiger Platz, darin die Vorlage Marktplatz
  const platz = [];
  { const n = 9, w0 = rnd() * Math.PI;
    for (let k = 0; k < n; k++) { const w = w0 + k / n * Math.PI * 2 + (rnd() - 0.5) * 0.3, r = zw(15, 20); platz.push([cx + Math.cos(w) * r, cz + Math.sin(w) * r]); } }
  const imPoly = (x, z, poly) => { let d = false; for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) { const [xi, zi] = poly[i], [xj, zj] = poly[j]; if ((zi > z) !== (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi) d = !d; } return d; };
  for (let j = 0; j < G; j++) for (let i = 0; i < G; i++) { const x = g0x + i + 0.5, z = g0z + j + 0.5; if (B[j * G + i] !== 1 && imPoly(x, z, platz)) B[j * G + i] = 3; }

  // 3. Gassen wachsen von den vorhandenen Straßen aus: senkrecht abzweigen, leicht gebogen weiterlaufen,
  // an eine andere Straße anschließen (Schleife) oder als Sackgasse enden. Zu nah parallel an einer Straße: abbrechen.
  // Manche Städte bekommen zuerst einen unregelmäßigen, nicht ganz geschlossenen Ring.
  const gasseEintragen = (p, breite, art) => {
    let stueck = [];
    const ab = () => { if (stueck.length > 1 && laenge(stueck) >= 16) strasseEintragen({ art, breite, punkte: neuAbtasten(stueck, 2) }); stueck = []; };
    for (const q of p) { const w = wertBei(q[0], q[1]); if (w === 1 || w === 3) ab(); else stueck.push(q); }
    ab();
  };
  const stil = rnd() < 0.4 ? "ring" : "gewachsen";
  if (stil === "ring") {
    const r0 = R * zw(0.4, 0.55), ox = zw(-12, 12), oz = zw(-12, 12), n = Math.round(2 * Math.PI * r0 / 3), w0 = rnd() * Math.PI * 2;
    const luecke = zw(0.12, 0.3), p = [];
    for (let k = 0; k <= n * (1 - luecke); k++) {
      const w = w0 + k / n * Math.PI * 2, r = r0 * (1 + 0.28 * nz.fbm(Math.cos(w) * 1.1 + 3, Math.sin(w) * 1.1 + 3, 3));
      p.push([cx + ox + Math.cos(w) * r, cz + oz + Math.sin(w) * r]);
    }
    gasseEintragen(p, 4, "ring");
  }
  const fremdeStrasse = (x, z, r, ausser) => {
    const i0 = Math.floor(x - g0x), j0 = Math.floor(z - g0z), rr = Math.ceil(r);
    for (let dj = -rr; dj <= rr; dj += 1) for (let di = -rr; di <= rr; di += 1) {
      if (di * di + dj * dj > r * r) continue;
      const i = i0 + di, j = j0 + dj; if (i < 0 || j < 0 || i >= G || j >= G) continue;
      const e = EIG[j * G + i]; if (e >= 0 && e !== ausser) return e;
    }
    return -1;
  };
  const wachsen = (ziel, breite, art, startArten, maxL) => {
    let gewachsen = 0;
    for (let v = 0; v < ziel * 25 && gewachsen < ziel; v++) {
      const quellen = strassen.map((q, k) => [q, k]).filter(([q]) => startArten.includes(q.art));
      if (!quellen.length) break;
      const [s, sk] = quellen[Math.floor(rnd() * quellen.length)];
      if (s.punkte.length < 6) continue;
      const i = 2 + Math.floor(rnd() * (s.punkte.length - 4)), P = s.punkte[i];
      if (rnd() > Math.exp(-dMitte(P[0], P[1]) / (R * 0.9))) continue;   // innen öfter abzweigen
      const t = Math.atan2(s.punkte[i + 1][1] - s.punkte[i - 1][1], s.punkte[i + 1][0] - s.punkte[i - 1][0]);
      let w = t + (rnd() < 0.5 ? 1 : -1) * Math.PI / 2 + (rnd() - 0.5) * 0.6;
      let x = P[0] + Math.cos(w) * (s.breite / 2 + 1), z = P[1] + Math.sin(w) * (s.breite / 2 + 1);
      if (dMitte(x, z) < 24 || wertBei(x, z) !== 0) continue;
      const p = [P.slice(), [x, z]], biegung = (rnd() - 0.5) * 0.08, L = zw(maxL * 0.45, maxL);
      let l = 0, verbunden = false;
      while (l < L) {
        w += biegung + (rnd() - 0.5) * 0.2;
        const nx = x + Math.cos(w) * 2, nzz = z + Math.sin(w) * 2;
        if (dMitte(nx, nzz) > R - 3) break;
        const wert = wertBei(nx, nzz);
        if (wert === 1 || wert === 4) break;
        l += 2;
        const e = fremdeStrasse(nx, nzz, 2.5, l < 10 ? sk : -2);
        if (e >= 0) { p.push([nx, nzz]); verbunden = true; break; }
        if (wert === 3) break;
        if (l >= 8 && fremdeStrasse(nx, nzz, 21, l < 26 ? sk : -2) >= 0) {
          // Straße voraus? dann bis dorthin weiterführen, sonst (parallel) aufhören
          let voraus = false;
          for (let d = 2; d <= 18; d += 2) { const qx = nx + Math.cos(w) * d, qz = nzz + Math.sin(w) * d; const e2 = fremdeStrasse(qx, qz, 1.5, sk); if (e2 >= 0) { voraus = true; break; } }
          if (!voraus) break;
        }
        x = nx; z = nzz; p.push([x, z]);
      }
      if (laenge(p) < (verbunden ? 16 : 20)) continue;
      strasseEintragen({ art, breite, punkte: neuAbtasten(p, 2) });
      gewachsen++;
    }
  };
  const flaecheFrei = B.reduce((n, v) => n + (v === 0 ? 1 : 0), 0) / (Math.PI * R * R);
  // Stadthäuser sind 8–9 m tief: weniger Gassen als früher, damit zwischen zwei Gassen Häuser Rücken an Rücken passen
  wachsen(Math.round(zw(8, 12) * flaecheFrei), zw(3.5, 4.5), "gasse", ["haupt", "ring"], 75);
  wachsen(Math.round(zw(6, 9) * flaecheFrei), 3, "gasse", ["haupt", "ring", "gasse"], 60);
  wachsen(Math.round(zw(2, 4) * flaecheFrei), 2.5, "stich", ["gasse", "ring"], 30);

  // 4. Bauplätze an den Straßen: Punkte alle 2 m auf beiden Seiten, Normale zeigt von der Straße weg
  const front = [];
  for (const s of strassen) {
    const p = s.punkte;
    for (let k = 0; k < p.length; k++) {
      const a = p[Math.max(0, k - 1)], b = p[Math.min(p.length - 1, k + 1)];
      const L = hyp(b[0] - a[0], b[1] - a[1]) || 1, tx = (b[0] - a[0]) / L, tz = (b[1] - a[1]) / L;
      for (const sg of [1, -1]) front.push({ x: p[k][0], z: p[k][1], nx: -tz * sg, nz: tx * sg, hb: s.breite / 2, art: s.art, d: dMitte(p[k][0], p[k][1]) });
    }
  }
  for (let k = 0; k < platz.length; k++) {
    const a = platz[k], b = platz[(k + 1) % platz.length], L = hyp(b[0] - a[0], b[1] - a[1]);
    let nx = (b[1] - a[1]) / L, nzz = -(b[0] - a[0]) / L;
    const mx = (a[0] + b[0]) / 2, mz = (a[1] + b[1]) / 2;
    if (nx * (mx - cx) + nzz * (mz - cz) < 0) { nx = -nx; nzz = -nzz; }
    for (let t = 1; t < L; t += 2) front.push({ x: a[0] + (b[0] - a[0]) * t / L, z: a[1] + (b[1] - a[1]) * t / L, nx, nz: nzz, hb: 0, art: "platz", d: dMitte(a[0], a[1]) });
  }

  // Gebäude auf einen Bauplatz setzen: Vorderseite zur Straße, Grundriss frei, Gelände nicht zu steil
  const setzen = (vorlage, f, rueck, abstand, extra = {}) => {
    const v = STADT_VORLAGEN[vorlage], [x0, x1, z0, z1] = v.r;
    const th = Math.atan2(-f.nx, -f.nz), c = Math.cos(th), s = Math.sin(th);
    const xa = [c, -s], za = [s, c];
    const Fx = f.x + f.nx * (f.hb + rueck), Fz = f.z + f.nz * (f.hb + rueck);
    const mx = (x0 + x1) / 2, Ox = Fx - xa[0] * mx - za[0] * z1, Oz = Fz - xa[1] * mx - za[1] * z1;
    const ecke = (a, b) => [Ox + xa[0] * a + za[0] * b, Oz + xa[1] * a + za[1] * b];
    const ecken = [ecke(x0, z0), ecke(x1, z0), ecke(x1, z1), ecke(x0, z1)];
    const e = abstand;
    const minx = Math.floor(Math.min(...ecken.map((q) => q[0])) - e - 1), maxx = Math.ceil(Math.max(...ecken.map((q) => q[0])) + e + 1);
    const minz = Math.floor(Math.min(...ecken.map((q) => q[1])) - e - 1), maxz = Math.ceil(Math.max(...ecken.map((q) => q[1])) + e + 1);
    const kern = [], rand = [];
    for (let z = minz; z <= maxz; z++) for (let x = minx; x <= maxx; x++) {
      const px = x + 0.5 - Ox, pz = z + 0.5 - Oz, a = px * xa[0] + pz * xa[1], b = px * za[0] + pz * za[1];
      const k = zelleBei(x + 0.5, z + 0.5);
      if (a >= x0 && a <= x1 && b >= z0 && b <= z1) { if (k < 0 || (B[k] !== 0 && B[k] !== 5)) return null; kern.push(k); }
      else if (a >= x0 - e && a <= x1 + e && b >= z0 - e && b <= z1 + e) { if (k < 0) return null; if (B[k] === 4) return null; rand.push(k); }
    }
    if (!kern.length) return null;
    const hs = ecken.concat([ecke(mx, (z0 + z1) / 2)]).map((q) => hoehe(q[0], q[1]));
    if (Math.max(...hs) - Math.min(...hs) > (extra.maxGefaelle || 3.5)) return null;
    for (const k of kern) B[k] = 4;
    for (const k of rand) if (B[k] === 0) B[k] = 5;
    const g = { vorlage, x: Ox, z: Oz, dreh: th * 180 / Math.PI, mitte: ecke(mx, (z0 + z1) / 2), front: [Fx, Fz], ecken, ...extra };
    delete g.maxGefaelle;
    gebaeude.push(g);
    return g;
  };
  const besterPlatz = (vorlage, kandidaten, wertung, rueck, abstand, extra) => {
    const liste = kandidaten.map((f) => [wertung(f), f]).filter((q) => isFinite(q[0])).sort((a, b) => a[0] - b[0]);
    for (let k = 0; k < Math.min(liste.length, 600); k++) {
      const g = setzen(vorlage, liste[k][1], rueck, abstand, extra);
      if (g) return g;
    }
    return null;
  };

  // Markt: mittig auf dem Platz, nach der Hauptstraße ausgerichtet
  {
    let best = null, bd = Infinity;
    for (const s of strassen) if (s.art === "haupt") for (let k = 1; k < s.punkte.length; k++) { const d = dMitte(...s.punkte[k]); if (d < bd) { bd = d; best = [s.punkte[k - 1], s.punkte[k]]; } }
    const th = best ? Math.atan2(best[1][0] - best[0][0], best[1][1] - best[0][1]) : 0, c = Math.cos(th), s = Math.sin(th);
    gebaeude.push({ vorlage: "stadt_marktplatz", x: cx - c * 6 - s * -6, z: cz + s * 6 - c * -6, dreh: th * 180 / Math.PI, mitte: [cx, cz], ecken: [], front: [cx, cz] });
  }
  const amPlatzOderHaupt = (maxD) => front.filter((f) => (f.art === "platz" || f.art === "haupt") && f.d < maxD);
  // Kern: Auktionshaus und Lager zuerst, dann die Werkhöfe so nah am Markt wie möglich
  const kernListe = ["stadt_auktionshaus", "stadt_lager", ...STADT_KERN.slice().sort(() => rnd() - 0.5)];
  for (const v of kernListe) besterPlatz(v, amPlatzOderHaupt(75).concat(front.filter((f) => f.art === "ring" && f.d < 75)), (f) => f.d + rnd() * 6 + (f.art === "ring" ? 8 : 0), 0.6, 1.2);
  // Rathaus mit Aufgabentafel, Fraktionshaus gegenüber, Gasthaus an der größten Straße
  const rathaus = besterPlatz("stadt_rathaus", amPlatzOderHaupt(85), (f) => f.d + rnd() * 4, 1, 1.5);
  if (rathaus) besterPlatz("stadt_aufgabentafel", front.filter((f) => f.d < 95), (f) => hyp(f.x - rathaus.front[0], f.z - rathaus.front[1]), 0.2, 0.3);
  besterPlatz("stadt_fraktionshaus", amPlatzOderHaupt(90), (f) => f.d - (rathaus ? 0.7 * hyp(f.x - rathaus.mitte[0], f.z - rathaus.mitte[1]) : 0) + rnd() * 4, 1, 1.5);
  const breiteste = Math.max(...strassen.filter((s) => s.art === "haupt").map((s) => s.breite), 0);
  besterPlatz("stadt_gasthaus", front.filter((f) => f.art === "haupt"), (f) => Math.abs(f.d - 48) + rnd() * 8 - (f.hb * 2 >= breiteste ? 6 : 0), 1, 1.5);
  // Wachtürme an den Toren
  for (const t of tore) besterPlatz("stadt_wache", front.filter((f) => f.art === "haupt" && hyp(f.x - t[0], f.z - t[1]) < 30), (f) => hyp(f.x - t[0], f.z - t[1]), 0.8, 1, { maxGefaelle: 4 });
  // Schrein: ruhige Lage an einer Gasse, weg von den Hauptstraßen
  const hauptPunkte = strassen.filter((s) => s.art === "haupt").flatMap((s) => s.punkte.filter((_, k) => k % 4 === 0));
  const abstandHaupt = (f) => hauptPunkte.reduce((m, q) => Math.min(m, hyp(f.x - q[0], f.z - q[1])), 1e9);
  besterPlatz("stadt_schrein", front.filter((f) => f.art !== "haupt" && f.art !== "platz"), (f) => Math.abs(f.d - R * 0.62) * 0.5 - Math.min(40, abstandHaupt(f)) + rnd() * 6, 1, 2.5);
  // Vier kaufbare Wohnhäuser an Gassen, verteilt über die Stadt
  const kaufbar = [];
  for (const v of ["stadt_wohnhaus_1", "stadt_wohnhaus_2", "stadt_wohnhaus_3", "stadt_wohnhaus_4"]) {
    const g = besterPlatz(v, front.filter((f) => f.art !== "haupt" && f.art !== "platz" && f.d > R * 0.38 && f.d < R * 0.85 && kaufbar.every((q) => hyp(f.x - q.mitte[0], f.z - q.mitte[1]) > 35)), () => rnd(), 1.5, 2, { kaufbar: 1 });
    if (g) kaufbar.push(g);
  }
  // Füllen: Wohnhäuser entlang aller Straßen, innen dicht, außen lockerer
  const reihen = front.map((f) => [f.d + rnd() * 30, f]).sort((a, b) => a[0] - b[0]).map((q) => q[1]);
  for (const f of reihen) {
    const t = f.d / R;
    if (t > 0.8 && rnd() > 0.9) continue;
    const liste = t < 0.5 ? STADT_FUELLER_INNEN : (rnd() < 0.35 ? STADT_FUELLER_INNEN : STADT_FUELLER_AUSSEN);
    const v = liste[Math.floor(rnd() * liste.length)], rueck = t < 0.6 ? zw(0.2, 0.6) : zw(0.4, 1.2), abstand = t < 0.6 ? zw(0.2, 0.5) : zw(0.5, 1.2);
    // passt das gewählte Haus nicht (Kurve, Hang), das kleinste versuchen
    if (!setzen(v, f, rueck, abstand) && v !== "stadt_wohnhaus_1") setzen(rnd() < 0.5 ? "stadt_wohnhaus_1" : "stadt_wohnhaus_2", f, rueck, abstand);
  }
  // Hinterhäuser: in den Blöcken zwischen den Gassen eine zweite Reihe hinter der ersten, mit schmalem Durchgang
  for (const f of reihen) {
    if (f.art === "platz" || f.d / R > 0.9) continue;
    const v = STADT_FUELLER_INNEN[Math.floor(rnd() * STADT_FUELLER_INNEN.length)];
    const r1 = 8.5 + 0.5 + zw(1.2, 2.5);
    setzen(v, f, r1, zw(0.2, 0.6));
    if (f.d / R < 0.7) setzen(STADT_FUELLER_INNEN[Math.floor(rnd() * STADT_FUELLER_INNEN.length)], f, r1 + 9 + zw(1.2, 2.5), zw(0.2, 0.6));
  }

  // 5. Holzmauer: ein Ring 3,5 m außerhalb der äußersten Häuser und Gassen (die Landstraßen zählen nicht), geglättet.
  // Tore, wo Straßen den Ring kreuzen; über Wasser bleibt sie offen. Ergebnis: offene Abschnitte (Linienzüge, 2 m Schritt).
  const mauer = { abschnitte: [], tore: [] };
  {
    const NB = 120, rb = new Float64Array(NB).fill(0);
    const eintragen = (x, z) => { const w = Math.atan2(z - cz, x - cx); const b = ((Math.round(w / (2 * Math.PI) * NB) % NB) + NB) % NB; rb[b] = Math.max(rb[b], dMitte(x, z)); };
    for (const g of gebaeude) for (let k = 0; k < g.ecken.length; k++) { const a = g.ecken[k], b = g.ecken[(k + 1) % g.ecken.length]; eintragen(a[0], a[1]); eintragen((a[0] + b[0]) / 2, (a[1] + b[1]) / 2); }
    for (const st of strassen) if (!st.vonWeg) for (const q of st.punkte) eintragen(q[0], q[1]);
    for (const q of platz) eintragen(q[0], q[1]);
    let r = Array.from({ length: NB }, (_, b) => { let m = 25; for (let d = -3; d <= 3; d++) m = Math.max(m, rb[(b + d + NB) % NB]); return m + 3.5; });
    for (let it = 0; it < 6; it++) r = r.map((v, b) => Math.max(v, (r[(b - 2 + NB) % NB] + r[(b - 1 + NB) % NB] + v + r[(b + 1) % NB] + r[(b + 2) % NB]) / 5 - 0.5));
    let ring = r.map((v, b) => { const w = b / NB * 2 * Math.PI; return [cx + Math.cos(w) * v, cz + Math.sin(w) * v]; });
    ring = neuAbtasten(ring.concat([ring[0]]), 2); ring.pop();
    // Tore: Schnittpunkte aller Straßen mit dem Ring
    const schnitt = (a, b, c, d) => {
      const r1 = [b[0] - a[0], b[1] - a[1]], r2_ = [d[0] - c[0], d[1] - c[1]], den = r1[0] * r2_[1] - r1[1] * r2_[0];
      if (Math.abs(den) < 1e-9) return null;
      const t = ((c[0] - a[0]) * r2_[1] - (c[1] - a[1]) * r2_[0]) / den, u = ((c[0] - a[0]) * r1[1] - (c[1] - a[1]) * r1[0]) / den;
      return t >= 0 && t <= 1 && u >= 0 && u <= 1 ? [a[0] + t * r1[0], a[1] + t * r1[1]] : null;
    };
    // Hauptstraßen enden am Stadtkreis, laufen aber weiter: Enden am Rand 40 m verlängern
    const verlaengert = (p) => {
      const o = p.slice(), lang = (a, b) => { const L = hyp(a[0] - b[0], a[1] - b[1]) || 1; return [a[0] + (a[0] - b[0]) / L * 40, a[1] + (a[1] - b[1]) / L * 40]; };
      if (p.length > 2 && dMitte(...p[0]) > R - 12) o.unshift(lang(p[0], p[2]));
      if (p.length > 2 && dMitte(...p[p.length - 1]) > R - 12) o.push(lang(p[p.length - 1], p[p.length - 3]));
      return o;
    };
    for (const st of strassen) { const pk = st.art === "haupt" ? verlaengert(st.punkte) : st.punkte; for (let k = 1; k < pk.length; k++) for (let i = 0; i < ring.length; i++) {
      const q = schnitt(pk[k - 1], pk[k], ring[i], ring[(i + 1) % ring.length]);
      if (q && !mauer.tore.some((t) => hyp(t[0] - q[0], t[1] - q[1]) < 16)) {
        const a = ring[i], b = ring[(i + 1) % ring.length], L = hyp(b[0] - a[0], b[1] - a[1]) || 1;
        mauer.tore.push([q[0], q[1], st.breite, (b[0] - a[0]) / L, (b[1] - a[1]) / L]);
      }
    } }
    // Torhaus aus dem Baukasten: 8 m entlang der Mauer, mittig auf dem Schnittpunkt
    const TOR_HALB = 4;
    const offen = (q) => nassBei(q[0], q[1]) || mauer.tore.some((t) => hyp(t[0] - q[0], t[1] - q[1]) < TOR_HALB + 0.5);
    // beim ersten offenen Punkt anfangen, damit kein Abschnitt über das Ringende läuft
    let start = ring.findIndex(offen); if (start < 0) start = 0;
    let lauf = [];
    for (let k = 0; k <= ring.length; k++) {
      const q = ring[(start + k) % ring.length];
      if (offen(q)) { if (lauf.length > 1) mauer.abschnitte.push(lauf); lauf = []; }
      else lauf.push(q);
    }
    if (lauf.length > 1) mauer.abschnitte.push(lauf);
    // Abschnitte genau an die Tortürme heranführen
    for (const ab of mauer.abschnitte) for (const ende of [0, 1]) {
      const q = ende ? ab[ab.length - 1] : ab[0];
      for (const t of mauer.tore) {
        if (hyp(t[0] - q[0], t[1] - q[1]) > TOR_HALB + 3) continue;
        const e1 = [t[0] + t[3] * TOR_HALB, t[1] + t[4] * TOR_HALB], e2 = [t[0] - t[3] * TOR_HALB, t[1] - t[4] * TOR_HALB];
        const e = hyp(e1[0] - q[0], e1[1] - q[1]) < hyp(e2[0] - q[0], e2[1] - q[1]) ? e1 : e2;
        if (ende) ab.push(e); else ab.unshift(e);
        break;
      }
    }
  }

  const r2 = (v) => Math.round(v * 100) / 100;
  return {
    mauer: { abschnitte: mauer.abschnitte.map((a) => a.map((q) => [r2(q[0]), r2(q[1])])), tore: mauer.tore.map((t) => [r2(t[0]), r2(t[1]), t[2], r2(t[3] * 1000) / 1000, r2(t[4] * 1000) / 1000]) },
    name: m.name || "", x: r2(cx), z: r2(cz), radius: R, variante: m.variante || 0,
    strassen: strassen.map((s) => ({ art: s.art, breite: s.breite, ...(s.vonWeg ? { vonWeg: 1 } : {}), punkte: s.punkte.map((q) => [r2(q[0]), r2(q[1])]) })),
    platz: platz.map((q) => [r2(q[0]), r2(q[1])]),
    gebaeude: gebaeude.map((g) => ({ vorlage: g.vorlage, x: r2(g.x), z: r2(g.z), dreh: r2(g.dreh), ...(g.kaufbar ? { kaufbar: 1 } : {}),
      ecken: g.ecken.map((q) => [r2(q[0]), r2(q[1])]) })),
  };
}

function staedtePlanen(marker, welt, fortschritt) {
  const liste = marker.filter((m) => m.typ === "stadt");
  return liste.map((m, k) => { if (fortschritt) fortschritt(k / liste.length); return stadtPlanen(m, welt); });
}

// Export: Gassen und Platz als Weg-Textur, Gelände unter Gassen, Platz und Gebäuden einebnen.
// Trägt die Bodenhöhe jedes Gebäudes als y ein. out = Höhen M×M, maske = Weg-Maske (wird ergänzt).
function staedteEinarbeiten(out, M, N, staedte, maske, welt) {
  const mpp = welt / M, h = welt / 2;
  const px = (x) => (x + h) / mpp - 0.5;            // Meter -> Pixelmitte
  const hBei = (x, z) => { const fx = Math.max(0, Math.min(M - 1.001, px(x))), fz = Math.max(0, Math.min(M - 1.001, px(z))); const i0 = Math.floor(fx), j0 = Math.floor(fz), tx = fx - i0, tz = fz - j0, i = j0 * M + i0;
    return out[i] * (1 - tx) * (1 - tz) + out[i + 1] * tx * (1 - tz) + out[i + M] * (1 - tx) * tz + out[i + M + 1] * tx * tz; };
  for (const st of staedte) {
    // Gassen (die Hauptstraßen aus dem Wegenetz sind schon eingearbeitet) als Wege mit geglätteter Geländehöhe
    const gassen = st.strassen.filter((s) => !s.vonWeg).map((s) => {
      let hs = s.punkte.map((q) => hBei(q[0], q[1]));
      for (let r = 0; r < 3; r++) hs = hs.map((v, k) => (hs[Math.max(0, k - 2)] + hs[Math.max(0, k - 1)] + v + hs[Math.min(hs.length - 1, k + 1)] + hs[Math.min(hs.length - 1, k + 2)]) / 5);
      return { typ: "gasse", breite: s.breite, punkte: s.punkte.map((q, k) => [(q[0] + h) / (welt / N), (q[1] + h) / (welt / N), hs[k]]), bruecke: s.punkte.map(() => 0) };
    });
    if (gassen.length) wegeEinarbeiten(out, M, N, gassen, null, welt);   // nur Gelände, die Maske kommt aus pflasterMaske
    // Platz: eben auf mittlere Höhe, Kopfstein
    const poly = st.platz;
    if (poly && poly.length > 2) {
      const xs = poly.map((q) => q[0]), zs = poly.map((q) => q[1]);
      const x0 = Math.floor(px(Math.min(...xs) - 5)), x1 = Math.ceil(px(Math.max(...xs) + 5)), z0 = Math.floor(px(Math.min(...zs) - 5)), z1 = Math.ceil(px(Math.max(...zs) + 5));
      const drin = (x, z) => { let d = false; for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) { const [xi, zi] = poly[i], [xj, zj] = poly[j]; if ((zi > z) !== (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi) d = !d; } return d; };
      let summe = 0, n = 0;
      for (let j = z0; j <= z1; j++) for (let i = x0; i <= x1; i++) { const x = (i + 0.5) * mpp - h, z = (j + 0.5) * mpp - h; if (drin(x, z)) { summe += out[j * M + i]; n++; } }
      const ziel = n ? summe / n : 0;
      for (let j = z0; j <= z1; j++) for (let i = x0; i <= x1; i++) {
        if (i < 0 || j < 0 || i >= M || j >= M) continue;
        const x = (i + 0.5) * mpp - h, z = (j + 0.5) * mpp - h, k = j * M + i;
        if (drin(x, z)) { out[k] = ziel; continue; }
        let dmin = 1e9;
        for (let a = 0, b = poly.length - 1; a < poly.length; b = a++) {
          const [ax, az] = poly[b], [bx, bz] = poly[a], dx = bx - ax, dz = bz - az, LL = dx * dx + dz * dz || 1;
          let t = ((x - ax) * dx + (z - az) * dz) / LL; t = Math.max(0, Math.min(1, t));
          dmin = Math.min(dmin, hyp(x - ax - t * dx, z - az - t * dz));
        }
        if (dmin < 5) out[k] += (ziel - out[k]) * (1 - smoothstep(0, 5, dmin));
      }
    }
    // Gebäude: Grundriss + 1 m eben auf die mittlere Höhe, 3 m Böschung. Die Böschung eines Nachbarn ändert keinen Bauplatz.
    const fest = new Set();
    for (const g of st.gebaeude) {
      const e = g.ecken;
      if (!e || e.length < 4) { g.y = +hBei(st.x, st.z).toFixed(2); continue; }
      const ux = [e[1][0] - e[0][0], e[1][1] - e[0][1]], uz = [e[3][0] - e[0][0], e[3][1] - e[0][1]];
      const lx = hyp(...ux), lz = hyp(...uz);
      const ax = [ux[0] / lx, ux[1] / lx], az = [uz[0] / lz, uz[1] / lz];
      const xs = e.map((q) => q[0]), zs = e.map((q) => q[1]);
      const i0 = Math.max(0, Math.floor(px(Math.min(...xs) - 5))), i1 = Math.min(M - 1, Math.ceil(px(Math.max(...xs) + 5)));
      const j0 = Math.max(0, Math.floor(px(Math.min(...zs) - 5))), j1 = Math.min(M - 1, Math.ceil(px(Math.max(...zs) + 5)));
      const abst = (x, z) => { const rx = x - e[0][0], rz = z - e[0][1], a = rx * ax[0] + rz * ax[1], b = rx * az[0] + rz * az[1];
        const da = a < 0 ? -a : a > lx ? a - lx : 0, db = b < 0 ? -b : b > lz ? b - lz : 0; return hyp(da, db); };
      let summe = 0, n = 0;
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) if (abst((i + 0.5) * mpp - h, (j + 0.5) * mpp - h) === 0) { summe += out[j * M + i]; n++; }
      const ziel = n ? summe / n : hBei((e[0][0] + e[2][0]) / 2, (e[0][1] + e[2][1]) / 2);
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const d = abst((i + 0.5) * mpp - h, (j + 0.5) * mpp - h), k = j * M + i;
        if (d === 0) { out[k] = ziel; fest.add(k); } else if (fest.has(k)) continue; else if (d <= 1) out[k] = ziel; else if (d < 4) out[k] += (ziel - out[k]) * (1 - smoothstep(1, 4, d));
      }
      g.y = +ziel.toFixed(2);
    }
    pflasterMaske(st, maske, M, mpp, h);
    // Mauerstücke à 2 m (Ursprung = Anfang der Außenkante, Dicke nach innen = lokales -z), auf die tiefste Stelle gesetzt
    if (st.mauer) {
      const stuecke = [];
      for (const ab of st.mauer.abschnitte) for (let k = 1; k < ab.length; k++) {
        let a = ab[k - 1], b = ab[k];
        if (hyp(b[0] - a[0], b[1] - a[1]) < 1) continue;
        const mx = (a[0] + b[0]) / 2, mz = (a[1] + b[1]) / 2;
        if (-(b[1] - a[1]) * (mx - st.x) + (b[0] - a[0]) * (mz - st.z) < 0) [a, b] = [b, a];   // lokales +z nach außen
        const y = Math.min(hBei(a[0], a[1]), hBei(b[0], b[1]), hBei(mx, mz)) - 0.25;
        stuecke.push([+a[0].toFixed(2), +a[1].toFixed(2), +y.toFixed(2), +(Math.atan2(-(b[1] - a[1]), b[0] - a[0]) * 180 / Math.PI).toFixed(1)]);
      }
      st.mauer.stuecke = stuecke;
      // Torhäuser (Vorlage torhaus_holz, 8 m entlang der Mauer, Außenseite +z): Ursprung 4 m vor dem Schnittpunkt
      st.mauer.torhaeuser = st.mauer.tore.map((t) => {
        let ux = t[3] || 1, uz = t[4] || 0;
        if (-uz * (t[0] - st.x) + ux * (t[1] - st.z) < 0) { ux = -ux; uz = -uz; }
        const ax = t[0] - ux * 4, az = t[1] - uz * 4;
        const y = Math.min(hBei(t[0], t[1]), hBei(ax, az), hBei(t[0] + ux * 4, t[1] + uz * 4)) - 0.1;
        return [+ax.toFixed(2), +az.toFixed(2), +y.toFixed(2), +(Math.atan2(-uz, ux) * 180 / Math.PI).toFixed(1)];
      });
    }
  }
  return staedte;
}

// Weiche Vereinigung zweier Abstände: rundet Innenecken mit Radius ~k ab
function smin(a, b, k) { const t = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - t * t * k * 0.25; }

// Pflaster einer Stadt als Abstandsfeld: alle Straßen (auch die Landstraßen in der Stadt) und der Platz, weich vereinigt,
// damit Einmündungen gerundet sind. Der Rand ist leicht unruhig und läuft über ~3 m aus, statt in 2-m-Treppen abzubrechen.
function pflasterMaske(st, maske, M, mpp, h) {
  const K = 2.5, RAND0 = -1.0, RAND1 = 1.5;
  const nz = makeNoise((Math.round(st.x * 13 + st.z * 7) >>> 0) + 5);
  const segs = [];
  for (const s of st.strassen) {
    const hb = s.breite / 2;
    for (let k = 1; k < s.punkte.length; k++) {
      const [ax, az] = s.punkte[k - 1], [bx, bz] = s.punkte[k], r = hb + K + RAND1 + 1;
      segs.push({ ax, az, dx: bx - ax, dz: bz - az, hb, x0: Math.min(ax, bx) - r, x1: Math.max(ax, bx) + r, z0: Math.min(az, bz) - r, z1: Math.max(az, bz) + r });
    }
  }
  for (const s of segs) s.LL = s.dx * s.dx + s.dz * s.dz || 1;
  const poly = st.platz && st.platz.length > 2 ? st.platz : null;
  const imPoly = (x, z) => { let d = false; for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) { const [xi, zi] = poly[i], [xj, zj] = poly[j]; if ((zi > z) !== (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi) d = !d; } return d; };
  const R = st.radius + 25, px = (x) => Math.floor((x + h) / mpp);
  const i0 = Math.max(0, px(st.x - R)), i1 = Math.min(M - 1, px(st.x + R)), j0 = Math.max(0, px(st.z - R)), j1 = Math.min(M - 1, px(st.z + R));
  for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
    const x = (i + 0.5) * mpp - h, z = (j + 0.5) * mpp - h;
    let d = 1e9;
    for (const s of segs) {
      if (x < s.x0 || x > s.x1 || z < s.z0 || z > s.z1) continue;
      let t = ((x - s.ax) * s.dx + (z - s.az) * s.dz) / s.LL; t = t < 0 ? 0 : t > 1 ? 1 : t;
      const e = hyp(x - s.ax - t * s.dx, z - s.az - t * s.dz) - s.hb;
      d = d > 1e8 ? e : smin(d, e, K);
    }
    if (poly) {
      let e = 1e9;
      for (let a = 0, b = poly.length - 1; a < poly.length; b = a++) {
        const [ax, az] = poly[b], [bx, bz] = poly[a], dx = bx - ax, dz = bz - az, LL = dx * dx + dz * dz || 1;
        let t = ((x - ax) * dx + (z - az) * dz) / LL; t = t < 0 ? 0 : t > 1 ? 1 : t;
        e = Math.min(e, hyp(x - ax - t * dx, z - az - t * dz));
      }
      if (imPoly(x, z)) e = -e;
      d = d > 1e8 ? e : smin(d, e, K);
    }
    if (d > RAND1 + 1.5) continue;
    d += 0.9 * nz.fbm(x / 7, z / 7, 3);
    const mk = Math.round(255 * (1 - smoothstep(RAND0, RAND1, d)));
    const k = j * M + i;
    if (mk > maske[k]) maske[k] = mk;
  }
}
