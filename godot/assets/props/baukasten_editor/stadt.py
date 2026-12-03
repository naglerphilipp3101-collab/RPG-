"""Pflichtgebäude jeder Stadt als Baukasten-Vorlagen (Philipp 30.11., Liste in /mnt/project-files/staedte/pflichtgebaeude.md).
Aufruf: python3 stadt.py   → data/gebaeude/stadt_*.json (Gruppe "Stadt" bzw. "Stadt: Werkhof")

Städte haben 3-m-Stockwerke (2-m-Wand + 1-m-Wand darüber, Ständer balken_3m) und Häuser bis 8 m Tiefe
(zwei 4-m-Flügel mit je einem Satteldach, Kehle dazwischen). Treppen bei 3 m: drei Holztreppen hintereinander
entlang der Rück- bzw. Vorderwand (6 m Lauf, braucht W >= 8), das Loch darüber mit Geländer.
Kleine Türme (Wache, Sanktum) bleiben bei 2-m-Stockwerken.
Teile mit Spielfunktion tragen "station" (id aus stations.json bzw. lager/schrein/tafel/…), das Gebäude "funktion"."""
import math, sys
from beispiele import Haus

BODEN = 0.1                    # Oberkante der Böden über dem Rasterpunkt: Möbel innen stehen auf y + 0,1


def felder(W, D):
    return {"vorne": [(x, 0, 0) for x in range(0, W, 2)],
            "rechts": [(W, -z, 90) for z in range(0, D, 2)],
            "hinten": [(x, -D, 180) for x in range(W, 0, -2)],
            "links": [(0, -z, 270) for z in range(D, 0, -2)]}


def ecken(W, D):
    return sorted({(x, 0) for x in range(0, W + 1, 2)} | {(x, -D) for x in range(0, W + 1, 2)} |
                  {(0, -z) for z in range(0, D + 1, 2)} | {(W, -z) for z in range(0, D + 1, 2)})


def feld(h, art, x, y, z, r, hs, stein=False):
    """Ein 2-m-Wandfeld der Höhe hs. T Tür, F Fenster, S Strebe, W Wand, O offen (nur Ständer/Balken)."""
    if art == "O":
        return
    if stein:
        unten = {"T": "steinwand_tuer"}.get(art, "steinwand_2x2")
        if art == "F":   # Schießscharten-artig: unten massiv, oben schmales Fenster
            h.t("steinwand_2x1", (x, y, z), (0, r, 0)); h.t("steinwand_fenster", (x, y + 1, z), (0, r, 0))
        else:
            h.t(unten, (x, y, z), (0, r, 0))
        if art == "T":
            h.t("tuer", (x, y, z), (0, r, 0))
        if hs == 3:
            h.t("steinwand_2x1", (x, y + 2, z), (0, r, 0))
        return
    if art == "T":
        h.t("wand_tuer", (x, y, z), (0, r, 0)); h.t("tuer", (x, y, z), (0, r, 0))
    elif art == "F":
        h.t("wand_fenster", (x, y, z), (0, r, 0))
    else:
        h.t("wand", (x, y, z), (0, r, 0))
        if art == "S":
            h.t("strebe_2m", (x, y, z), (0, r, 0))
    if hs == 3:
        h.t("wand_2x1", (x, y + 2, z), (0, r, 0))


def gelaender_loch(h, y, z_kante, nach_vorne):
    """Geländer an der Kante eines Treppenlochs x 0..6 (Treppe kommt bei x = 6 an, Wand bei x = 0).
    nach_vorne: das Loch liegt vor der Kante (Richtung +z), sonst dahinter."""
    if nach_vorne:   # Kante z_kante, Boden liegt dahinter (-z): Geländer läuft von x 0 nach 6, eingerückt nach -z
        for k in range(6):
            h.t("gelaender_1m_pfosten", (k, y, z_kante))
    else:            # Boden liegt davor (+z): von x 6 zurück zur Wand, eingerückt nach +z
        h.t("gelaender_pfosten_mitte", (6, y, z_kante), (0, 180, 0))
        for k in range(6, 1, -1):
            h.t("gelaender_1m_pfosten", (k, y, z_kante), (0, 180, 0))
        h.t("gelaender_1m", (1, y, z_kante), (0, 180, 0))


class Versatz:
    """Baut in lokalen Koordinaten und legt die Teile verschoben (ox, oz) und um ry gedreht ins Haus h
    (Godot: lokales +x -> (cos r, -sin r), lokales +z -> (sin r, cos r))."""
    def __init__(self, h, ox, oz, ry):
        self.h, self.ox, self.oz, self.ry = h, ox, oz, ry
        self.teile = h.teile

    def t(self, modell, pos, dreh=(0, 0, 0), kaputt=None):
        r = math.radians(self.ry); x, y, z = pos
        wx = self.ox + x * math.cos(r) + z * math.sin(r)
        wz = self.oz - x * math.sin(r) + z * math.cos(r)
        self.h.t(modell, (round(wx, 3), y, round(wz, 3)), (dreh[0], (dreh[1] + self.ry) % 360, dreh[2]), kaputt)


def gebaeude(h, W, D, stockwerke, hs=3, dach="sattel", stein_eg=False, oy=0, ohne_treppe=False, anschluss=None,
             dach_verlaengern=0):
    """Rechteckiges Stadtgebäude. stockwerke: Liste je Stockwerk {seite: Buchstaben}. D = 4 oder 8.
    anschluss: Seite ("rechts"/"links"), die an ein anderes Gebäude stößt (keine Wände, Ständer, Giebel dort).
    dach_verlaengern: das Dach läuft an der Anschluss-Seite so viele Meter weiter (in das andere Dach hinein)."""
    n = len(stockwerke); H = n * hs + oy
    F = felder(W, D)
    E = ecken(W, D)
    if anschluss:
        gx = W if anschluss == "rechts" else 0
        E = [e for e in E if e[0] != gx]
    # Treppenlöcher: Ebene -> Liste Bodenfelder (x, z)
    loecher = {}
    treppen = []
    if n > 1 and not ohne_treppe:
        for s in range(n - 1):
            y = s * hs + oy
            if hs == 3:
                assert W >= 8, "3-m-Treppe braucht 8 m Breite"
                hinten = s % 2 == 0
                z0 = -D + 0.05 if hinten else -1.05
                for k in range(3):
                    treppen.append(("treppe_holz", (2 * k, y + k, z0), (0, 270, 0)))
                reihe = -(D - 2) if hinten else 0
                loecher[y + hs] = [(x, reihe) for x in (0, 2, 4)]
                gelaender_loch(h, y + hs, -(D - 2) if hinten else -2, not hinten)
            else:
                treppen += [("treppe_holz", (W - 2, y, 0), (0, 0, 0)), ("treppe_holz", (W - 2, y + 1, -2), (0, 0, 0))]
                loecher[y + hs] = [(W - 2, -2)]
    for s, reihen in enumerate(stockwerke):
        y = s * hs + oy
        stein = stein_eg and s == 0
        for seite, liste in F.items():
            if seite == anschluss:
                continue
            for (x, z, r), art in zip(liste, reihen[seite]):
                feld(h, art, x, y, z, r, hs, stein)
        for x, z in E:
            if stein:
                h.t("steinpfeiler_2m", (x, y, z))
                if hs == 3:
                    h.t("steinpfeiler_1m", (x, y + 2, z))
            else:
                h.t("balken_%dm" % hs, (x, y, z), (0, 0, 90))
        if D == 8:   # Innenständer auf der Mittellinie alle 4 m
            for x in range(4, W, 4):
                h.t("balken_%dm" % hs, (x, y, -4), (0, 0, 90))
    for k in range(n + 1):
        y = k * hs + oy
        if k > 0 or not stein_eg:
            for seite, liste in F.items():
                if seite == anschluss:
                    continue
                for x, z, r in liste:
                    h.t("balken_2m", (x, y, z), (0, r, 0))
        if D == 8 and 0 < k:
            for x in range(0, W, 2):
                h.t("balken_2m", (x, y, -4))
        for x in range(0, W, 2):
            for z in range(0, -D, -2):
                if (x, z) in loecher.get(y, ()):
                    continue
                h.t("boden_2x2", (x, y, z))
    for t in treppen:
        h.t(*t)
    # Dach: je 4-m-Flügel ein Satteldach (bei D = 8 zwei Flügel mit Kehle), bei D = 4 wahlweise Walm
    if dach == "walm" and D == 4:
        for x in range(2, W - 2, 2):
            h.t("dach_2x2", (x, H, 0)); h.t("dach_2x2", (x + 2, H, -D), (0, 180, 0))
            h.t("balken_2m", (x, H + 2, -2)); h.t("dach_first", (x, H + 2, -2))
        for pos, r in (((0, H, 0), 0), ((0, H, -D), 270), ((W, H, 0), 90), ((W, H, -D), 180)):
            h.t("dach_grat_2x2", pos, (0, r, 0)); h.t("dach_grat_traufe", pos, (0, r, 0))
        for liste in F.values():
            for x, z, r in liste:
                h.t("dach_traufe", (x, H, z), (0, r, 0))
        return
    for oz in range(0, -D, -4):
        vorne_aussen = oz == 0; hinten_aussen = oz - 4 == -D
        for x in range(0, W, 2):
            h.t("dach_2x2", (x, H, oz))
            if vorne_aussen:
                h.t("dach_traufe", (x, H, oz))
            h.t("dach_2x2", (x + 2, H, oz - 4), (0, 180, 0))
            if hinten_aussen:
                h.t("dach_traufe", (x + 2, H, oz - 4), (0, 180, 0))
            h.t("balken_2m", (x, H + 2, oz - 2)); h.t("dach_first", (x, H + 2, oz - 2))
        for xv in range(W, W + dach_verlaengern, 2) if anschluss == "rechts" else range(-2, -dach_verlaengern - 2, -2):
            h.t("dach_2x2", (xv, H, oz)); h.t("dach_2x2", (xv + 2, H, oz - 4), (0, 180, 0))
            h.t("dach_first", (xv, H + 2, oz - 2))
        for gx, l_r in ((0, ("l", "r")), (W, ("r", "l"))):
            if anschluss and gx == (W if anschluss == "rechts" else 0):
                continue
            h.t("wand_dreieck", (gx, H, oz), (0, 90, 0)); h.t("wand_dreieck", (gx, H, oz - 4), (0, 270, 0))
            h.t("strebe_2m", (gx, H, oz), (0, 90, 0)); h.t("strebe_2m", (gx, H, oz - 4), (0, 270, 0))
            h.t("balken_2m", (gx, H, oz - 2), (0, 0, 90))
            h.t("dach_ortgang_" + l_r[0], (gx, H, oz))
            if vorne_aussen:
                h.t("dach_ecke_" + l_r[0], (gx, H, oz))
            h.t("dach_ortgang_" + l_r[1], (gx, H, oz - 4), (0, 180, 0))
            if hinten_aussen:
                h.t("dach_ecke_" + l_r[1], (gx, H, oz - 4), (0, 180, 0))
            h.t("dach_zier_" + l_r[0], (gx, H + 2, oz - 2))


def st(h, modell, pos, dreh=0, station=None):
    """Prop mit optionaler Spielfunktion."""
    h.t(modell, pos, (0, dreh, 0), kaputt=False)
    if station:
        h.teile[-1]["station"] = station


def neu(name, funktion, gruppe="Stadt"):
    h = Haus(name); h.gruppe = gruppe; h.funktion = funktion
    return h


def speichern(h, datei):
    h.speichern(datei)


# ======================================================================== Gebäude

def rathaus():
    h = neu("Rathaus", "rathaus")
    W, D = 12, 8
    gebaeude(h, W, D, [{"vorne": "FFTTFF", "rechts": "FWWF", "hinten": "FWFFWF", "links": "FWWF"},
                       {"vorne": "FFFFFF", "rechts": "FFFF", "hinten": "FFFFFF", "links": "FFFF"}], stein_eg=True)
    for x in (3.3, 8.7):
        st(h, "banner", (x, 0, 0.9))
    st(h, "anschlagtafel", (10.5, 0, 1.4), 0, "stadt_aufgaben")
    st(h, "laternenpfahl", (1.5, 0, 1.3)); st(h, "bank", (1.0, 0, 2.3), 180)
    # Ratssaal im Erdgeschoss: langer Tisch, Stühle
    for x in (4.2, 6.0, 7.8):
        st(h, "tisch", (x, BODEN, -4.0))
        st(h, "stuhl", (x, BODEN, -3.2), 180); st(h, "stuhl", (x, BODEN, -4.8))
    st(h, "stuhl", (9.3, BODEN, -4.0), 90, "rathaus")
    st(h, "kiste", (11.3, BODEN, -1.0), 15); st(h, "regal", (11.5, BODEN, -2.6), 90)
    return h


def gasthaus():
    h = neu("Gasthaus", "gasthaus")      # Übernachten, Teleportziel, Küche
    W, D = 10, 8
    gebaeude(h, W, D, [{"vorne": "FFTFF", "rechts": "FWFW", "hinten": "WFWFW", "links": "FWFW"},
                       {"vorne": "FFFFF", "rechts": "FFFF", "hinten": "FFFFF", "links": "FFFF"}])
    from dorf import terrasse
    terrasse(h, W, 0, 0, 2)
    for x in (1.5, 7.8):
        st(h, "tisch", (x, BODEN, 1.0)); st(h, "bank", (x, BODEN, 1.6), 180)
    st(h, "laterne", (4.4, BODEN, 1.8))
    # Schankraum und Küche
    st(h, "kochstelle", (8.6, BODEN, -6.6), 0, "kitchen")
    st(h, "fass", (9.4, BODEN, -4.9)); st(h, "fass", (9.4, BODEN, -4.2)); st(h, "regal", (6.8, BODEN, -7.55))
    for x, z in ((2.5, -2.6), (5.5, -2.6), (2.5, -5.2)):
        st(h, "tisch", (x, BODEN, z)); st(h, "bank", (x, BODEN, z - 0.75)); st(h, "bank", (x, BODEN, z + 0.75), 180)
    st(h, "tisch", (7.2, BODEN, -1.5), 90, "gasthaus")          # Theke: Übernachten / Teleport
    for x in (1.4, 4.4, 8.0):                                    # Zimmer oben
        st(h, "kiste", (x, 3 + BODEN, -0.7), 0)
    return h


def marktplatz():
    h = neu("Marktplatz", "markt")
    # Freie Fläche 12 x 12 (x 0..12, z 0..-12), Stände an drei Seiten, Brunnen in der Mitte
    for x, z, r in ((2, -1.2, 180), (5, -1.2, 180), (10, -1.2, 180), (1.2, -5, 90), (1.2, -8, 90),
                    (10.8, -5, 270), (10.8, -8, 270), (4, -10.8, 0), (8, -10.8, 0)):
        st(h, "marktstand", (x, 0, z), r, "markt")
    st(h, "brunnen", (6, 0, -6))
    for x, z in ((0.3, -0.3), (11.7, -0.3), (0.3, -11.7), (11.7, -11.7)):
        st(h, "laternenpfahl", (x, 0, z))
    st(h, "fraktionstafel", (7.6, 0, -0.6), 180, "fraktion_tafel")
    for x, z, mo in ((3.4, -2.6, "fass"), (3.0, -9.0, "kiste"), (9.2, -9.3, "fass"), (2.6, -6.4, "kiste"),
                     (9.4, -3.0, "kiste"), (8.6, -6.0, "bank")):
        st(h, mo, (x, 0, z), 20 if mo == "kiste" else 90)
    st(h, "karren", (6.4, 0, -2.4), 70)
    return h


def fraktionshaus():
    h = neu("Fraktionshaus", "fraktion")
    W, D = 8, 8
    gebaeude(h, W, D, [{"vorne": "FTTF", "rechts": "FWWF", "hinten": "FWWF", "links": "FWWF"},
                       {"vorne": "FFFF", "rechts": "FFFF", "hinten": "FFFF", "links": "FFFF"}])
    for x in (1.5, 6.5):
        st(h, "banner", (x, 0, 0.9), 0, "fraktion_banner")
    st(h, "fraktionstafel", (9.6, 0, 0.4), 0, "fraktion_tafel")
    st(h, "tisch", (4.0, BODEN, -3.2), 0, "fraktion_laden")
    st(h, "regal", (2.0, BODEN, -7.55)); st(h, "regal", (6.0, BODEN, -7.55))
    st(h, "kiste", (7.3, BODEN, -1.0)); st(h, "kiste", (7.3, BODEN, -1.8), 20)
    return h


def tafel(name, modell, station, funktion):
    h = neu(name, funktion)
    st(h, modell, (1.0, 0, -0.5), 0, station)
    st(h, "laterne", (2.2, 0, -0.3)); st(h, "bank", (1.0, 0, -2.2), 180)
    return h


def schrein():
    h = neu("Schrein", "schrein")
    for x in (0, 2, 4):
        for z in (0, -2, -4):
            h.t("steinboden_2x2", (x, 0, z))
    st(h, "schrein", (3.0, BODEN, -3.0), 0, "schrein")
    st(h, "bank", (3.0, BODEN, -0.7), 180); st(h, "bank", (0.8, BODEN, -3.0), 90); st(h, "bank", (5.2, BODEN, -3.0), 270)
    for x, z in ((0.4, -0.4), (5.6, -5.6)):
        st(h, "laternenpfahl", (x, BODEN, z))
    return h


def auktionshaus():
    h = neu("Auktionshaus", "auktionshaus")
    W, D = 8, 8
    gebaeude(h, W, D, [{"vorne": "FTTF", "rechts": "FWWF", "hinten": "WFFW", "links": "FWWF"},
                       {"vorne": "FFFF", "rechts": "FFFF", "hinten": "FWWF", "links": "FFFF"}])
    st(h, "tisch", (3.0, BODEN, -2.6), 0, "auktionshaus"); st(h, "tisch", (5.0, BODEN, -2.6))
    st(h, "stuhl", (3.0, BODEN, -3.4)); st(h, "stuhl", (5.0, BODEN, -3.4))
    st(h, "regal", (7.55, BODEN, -1.8), 270); st(h, "regal", (0.45, BODEN, -1.8), 90)
    st(h, "kiste", (7.2, BODEN, -5.6), 10); st(h, "kiste", (6.6, BODEN, -6.2), 40)
    st(h, "banner", (-0.8, 0, 0.8))
    return h


def stadtlager():
    h = neu("Stadtlager", "lager")
    W, D = 8, 8
    gebaeude(h, W, D, [{"vorne": "WTFW", "rechts": "WWWW", "hinten": "WWWW", "links": "WWWW"}])
    st(h, "regal", (2.0, BODEN, -7.55), 0, "lager"); st(h, "regal", (6.0, BODEN, -7.55))
    st(h, "regal", (0.45, BODEN, -2.5), 90); st(h, "regal", (0.45, BODEN, -5.5), 90)
    for x, z, mo in ((6.8, -1.2, "kiste"), (6.2, -2.0, "fass"), (7.0, -5.4, "kiste"), (5.6, -4.8, "fass"), (2.6, -5.0, "kiste")):
        st(h, mo, (x, BODEN, z), 15)
    st(h, "kiste", (8.6, 0, 0.6), 30); st(h, "fass", (-0.5, 0, 0.5))
    return h


def wache():
    h = neu("Wache", "wache")
    W, D = 8, 8
    gebaeude(h, W, D, [{"vorne": "WTFW", "rechts": "FWWF", "hinten": "WFFW", "links": "FWWF"},
                       {"vorne": "FFFF", "rechts": "FFFF", "hinten": "FFFF", "links": "FFFF"}], stein_eg=True)
    st(h, "banner", (8.8, 0, 0.6), 0, "wache"); st(h, "fass", (-0.5, 0, 0.5)); st(h, "bank", (-0.8, 0, -2.0), 90)
    st(h, "laternenpfahl", (-0.6, 0, 1.2))
    st(h, "tisch", (5.5, BODEN, -2.6)); st(h, "stuhl", (5.5, BODEN, -1.9), 180); st(h, "kiste", (7.2, BODEN, -5.4), 20)
    return h


def wohnhaeuser():
    """8 kaufbare Stadthäuser: 8 x 8 bis 12 x 8 m, 2 Stockwerke à 3 m, drei davon als L (Hauptflügel 4 m tief hinten,
    Seitenflügel 4 x 4 m vorne, First quer, Dach läuft 2 m ins Hauptdach)."""
    haeuser = []
    rechteck = (
        (8, ["FTFS", "SFFS", "FSFF", "SFFS"], False, False),
        (8, ["SFTF", "FWWF", "FFSF", "FWWF"], True, False),
        (10, ["FFTSF", "FSSF", "SFFSF", "FSSF"], False, True),
        (12, ["FSTFSF", "FWWF", "FSFFSF", "FWWF"], True, False),
        (10, ["SFTFS", "FWWF", "FWFWF", "FWWF"], False, False))
    for nr, (W, reihen, stein, terr) in enumerate(rechteck, start=1):
        h = neu("Wohnhaus %d (kaufbar, %d x 8 m)" % (nr, W), "wohnhaus")
        erd = dict(zip(("vorne", "rechts", "hinten", "links"), reihen))
        ober = {k: v.replace("T", "F") for k, v in erd.items()}
        gebaeude(h, W, 8, [erd, ober], stein_eg=stein)
        if terr:
            from dorf import terrasse
            terrasse(h, W, 0, 0, reihen[0].index("T"))
        einrichten(h, W, 8)
        haeuser.append(h)
    # L-Formen: Hauptflügel W x 4 (z -4..-8), Seitenflügel 4 x 4 vorne links oder rechts (z 0..-4)
    for nr, (W, seite, stein) in enumerate(((12, "links", False), (12, "rechts", True), (10, "links", True)), start=6):
        h = neu("Wohnhaus %d (kaufbar, L %d x 8 m)" % (nr, W), "wohnhaus")
        haupt = Versatz(h, 0, -4, 0)
        n = W // 2
        if seite == "links":    # Felder 0 und 1 der Vorderseite liegen im Seitenflügel: Durchgang innen
            v0 = "FT" + "F" * (n - 4) + "TF"
            v1 = "FT" + "F" * (n - 2)
        else:
            v0 = "FT" + "F" * (n - 4) + "TF"
            v1 = "F" * (n - 2) + "TF"
        gebaeude(haupt, W, 4, [{"vorne": v0, "rechts": "FW", "hinten": "F" * n, "links": "WF"},
                               {"vorne": v1, "rechts": "FF", "hinten": "F" * n, "links": "FF"}], stein_eg=stein)
        # Seitenflügel: lokal x läuft von vorne (z = 0) nach hinten zum Hauptflügel, Tür zur Hofseite
        if seite == "links":
            fl = Versatz(h, 4, 4 - 4, 90)       # lokal x 0..4 -> z 0..-4, lokal z 0..-4 -> x 4..0
            reihen = [{"vorne": "TF", "rechts": "", "hinten": "FW", "links": "FF"},
                      {"vorne": "FF", "rechts": "", "hinten": "FF", "links": "FF"}]
        else:
            fl = Versatz(h, W, 4 - 4, 90)       # x W-4..W
            reihen = [{"vorne": "FF", "rechts": "", "hinten": "TF", "links": "FF"},
                      {"vorne": "FF", "rechts": "", "hinten": "FF", "links": "FF"}]
        gebaeude(fl, 4, 4, reihen, stein_eg=stein, ohne_treppe=True, anschluss="rechts", dach_verlaengern=2)
        st(h, "bank", (6.0 if seite == "links" else 2.0, 0, -3.3), 180)
        st(h, "fass", (W - 4.5 if seite == "links" else 4.5, 0, -0.6)); st(h, "laterne", (5.0 if seite == "links" else W - 5.0, 0, -0.4))
        haeuser.append(h)
    return haeuser


def einrichten(h, W, D):
    """Ein wenig Hausrat drinnen und draußen (ohne den Treppenbereich x 0..6 an der Rückwand)."""
    st(h, "tisch", (W - 2.5, BODEN, -2.8)); st(h, "stuhl", (W - 2.5, BODEN, -2.0), 180); st(h, "stuhl", (W - 3.4, BODEN, -2.8), 90)
    st(h, "regal", (W - 0.45, BODEN, -5.0), 270); st(h, "kiste", (W - 1.0, 3 + BODEN, -1.0), 10)
    st(h, "bank", (1.0, 0, 0.7)); st(h, "fass", (W + 0.5, 0, -0.6))


# ======================================================================== Werkhöfe

def werkhof(name, funktion):
    return neu(name, funktion, "Stadt: Werkhof")


def schmiedehof():
    h = werkhof("Schmiedehof", "werkhof_schmiede")     # Schmelze, Waffenschmiede, Rüstungsschmiede
    gebaeude(h, 10, 8, [{"vorne": "OOOOO", "rechts": "OOWW", "hinten": "WWWWW", "links": "WWOO"}])
    st(h, "schmelzofen", (1.4, BODEN, -6.6), 0, "smelter")
    st(h, "esse", (5.0, BODEN, -7.0), 0, "weaponsmith"); st(h, "amboss", (5.1, BODEN, -5.4), 90)
    st(h, "werkbank", (8.4, BODEN, -7.45), 0, "armorer"); st(h, "amboss", (8.2, BODEN, -5.6), 20)
    st(h, "bottich", (2.6, BODEN, -4.6)); st(h, "kiste", (9.2, BODEN, -2.0), 15); st(h, "fass", (0.8, BODEN, -2.0))
    st(h, "kiste", (10.6, 0, -0.6), 15); st(h, "fass", (-0.5, 0, -0.5))
    return h


def holzwerkstatt():
    h = werkhof("Holzwerkstatt", "werkhof_holz")       # Tischlerei, Ingenieurswerkstatt
    gebaeude(h, 8, 8, [{"vorne": "OOOO", "rechts": "FWWF", "hinten": "WFFW", "links": "FWWF"}])
    st(h, "werkbank", (2.0, BODEN, -7.45), 0, "woodshop"); st(h, "werkbank", (6.0, BODEN, -7.45), 0, "engineer")
    for k in range(3):                                  # Holzstapel neben der Werkstatt
        h.t("balken_2m", (8.6 + 0.22 * k, 0.1, -1.5), (0, 90, 0), kaputt=False)
    h.t("balken_2m", (8.7, 0.3, -1.5), (0, 90, 0), kaputt=False)
    st(h, "kiste", (2.8, BODEN, -2.6), 25); st(h, "kiste", (6.6, BODEN, -2.4), 5)
    return h


def gerberei():
    h = werkhof("Gerberei", "werkhof_gerberei")
    gebaeude(h, 8, 8, [{"vorne": "OOOO", "rechts": "WWWW", "hinten": "WFFW", "links": "WWWW"}])
    st(h, "gerbrahmen", (2.0, BODEN, -6.4), 0, "tannery"); st(h, "gerbrahmen", (6.0, BODEN, -6.4))
    st(h, "bottich", (2.0, BODEN, -2.4)); st(h, "bottich", (3.4, BODEN, -2.6)); st(h, "fass", (7.0, BODEN, -1.6))
    st(h, "bottich", (1.2, 0, 1.0)); st(h, "fass", (7.4, 0, 0.6))
    return h


def weberei():
    h = werkhof("Weberei", "werkhof_weberei")          # Weberei, Färber
    gebaeude(h, 8, 8, [{"vorne": "FTTF", "rechts": "FFFF", "hinten": "FWWF", "links": "FFFF"}])
    st(h, "webstuhl", (2.0, BODEN, -6.0), 0, "loom"); st(h, "webstuhl", (5.6, BODEN, -6.0)); st(h, "regal", (7.55, BODEN, -3.0), 270)
    for x in (5.6, 6.8):
        st(h, "bottich", (x, 0, 1.0), 0, "dyer" if x < 6 else None)
    st(h, "kiste", (0.6, 0, 0.8), 20); st(h, "kiste", (1.0, BODEN, -2.0), 10)
    return h


def steinmetz():
    h = werkhof("Steinmetz", "werkhof_steinmetz")
    gebaeude(h, 8, 8, [{"vorne": "OOOO", "rechts": "OOOO", "hinten": "WWWW", "links": "OOWW"}])
    st(h, "steinblock", (2.0, BODEN, -4.4), 0, "stonecutter"); st(h, "steinblock", (6.0, BODEN, -5.0), 15)
    st(h, "werkbank", (4.0, BODEN, -7.45)); st(h, "steinblock", (6.4, BODEN, -1.8), 40)
    h.t("saeule", (9.4, 0, -2.6), (0, 0, 0), kaputt=True)
    return h


def juwelier():
    h = werkhof("Juwelier", "werkhof_juwelier")
    gebaeude(h, 8, 8, [{"vorne": "FTFF", "rechts": "FWWF", "hinten": "WWWW", "links": "FWWF"}])
    st(h, "werkbank", (4.0, BODEN, -7.45), 0, "jeweler"); st(h, "tisch", (5.2, BODEN, -2.6))
    st(h, "regal", (7.55, BODEN, -5.0), 270); st(h, "kiste", (1.2, BODEN, -6.6)); st(h, "laterne", (8.4, 0, 0.4))
    return h


def sanktum():
    h = werkhof("Arkanes Sanktum", "werkhof_sanktum")
    gebaeude(h, 8, 8, [{"vorne": "WTFW", "rechts": "FWWF", "hinten": "WFFW", "links": "FWWF"},
                       {"vorne": "FFFF", "rechts": "FFFF", "hinten": "FFFF", "links": "FFFF"}], stein_eg=True)
    st(h, "kristall_sockel", (6.0, BODEN, -2.6), 0, "arcana")
    st(h, "regal", (7.55, BODEN, -5.0), 270)
    st(h, "kristall_sockel", (-1.0, 0, 1.0))
    return h


def tor_holz():
    """Holz-Torhaus mit je 4 m Holzmauer links und rechts (Mauerreihe z 0..-1, außen = +z)."""
    h = neu("Stadttor Holz", "tor")
    h.t("torhaus_holz", (0, 0, 0), kaputt=False)
    for x in (-4, -2, 8, 10):
        h.t("festung_holz_2m", (x, 0, 0), kaputt=False)
        h.t("bruestung_holz_15_2m", (x, 3, 0), kaputt=False)
    st(h, "laternenpfahl", (-0.6, 0, 1.4)); st(h, "laternenpfahl", (8.6, 0, 1.4))
    return h


def main():
    alle = [("stadt_rathaus", rathaus()), ("stadt_gasthaus", gasthaus()), ("stadt_marktplatz", marktplatz()),
            ("stadt_auktionshaus", auktionshaus()), ("stadt_fraktionshaus", fraktionshaus()),
            ("stadt_fraktionstafel", tafel("Fraktionstafel", "fraktionstafel", "fraktion_tafel", "fraktion_tafel")),
            ("stadt_aufgabentafel", tafel("Stadt-Aufgabentafel", "anschlagtafel", "stadt_aufgaben", "stadt_aufgaben")),
            ("stadt_lager", stadtlager()), ("stadt_schrein", schrein()), ("stadt_wache", wache())]
    alle += [("stadt_wohnhaus_%d" % i, h) for i, h in enumerate(wohnhaeuser(), start=1)]
    alle += [("stadt_werkhof_schmiede", schmiedehof()), ("stadt_werkhof_holz", holzwerkstatt()),
             ("stadt_werkhof_gerberei", gerberei()), ("stadt_werkhof_weberei", weberei()),
             ("stadt_werkhof_steinmetz", steinmetz()), ("stadt_werkhof_juwelier", juwelier()),
             ("stadt_werkhof_sanktum", sanktum()), ("stadt_tor_holz", tor_holz())]
    for datei, h in alle:
        h.speichern(datei + ".json")


if __name__ == "__main__":
    main()
