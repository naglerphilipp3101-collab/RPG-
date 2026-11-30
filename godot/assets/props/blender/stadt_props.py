"""Stadt-Props für die Pflichtgebäude (30.11., Philipp): Tafeln, Marktstand, Banner, Schrein, Brunnen und die
Ausstattung der Werkhöfe. Jedes heil und kaputt, Boden bei z = 0, Mitte im Ursprung, Vorderseite nach -y.
Aufruf: python stadt_props.py -- <zielordner/modelle> [--nur esse,amboss] [--vorschau <ordner>]"""
import bpy, bmesh, math, sys, os
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import basis, props
from basis import M, quader, rundholz, drehkoerper, rohr, flaeche, klotz, brocken


# ======================================================================== Tafeln

def zettel(m, x0, x1, z0, z1, y, anzahl, kaputt):
    """Angeheftete Zettel (Stoff als Papier) auf einer Tafel, leicht schief."""
    for i in range(anzahl):
        if kaputt and i % 3 == 1:
            continue
        b = m.rnd.uniform(0.16, 0.24); h = m.rnd.uniform(0.2, 0.3)
        x = m.rnd.uniform(x0 + b / 2, x1 - b / 2); z = m.rnd.uniform(z0 + h / 2, z1 - h / 2)
        m.brett(b, 0.004, h, M((x, y, z), (0, m.rnd.uniform(-8, 8), 0)), "stoff", biegen=0.0, fase=0.0)
        m.teil(quader(0.012, 0.01, 0.012), "eisen", M((x, y - 0.004, z + h / 2 - 0.03)))


def tafel_geruest(m, kaputt, breite, hoehe=2.4, brett_h=1.0, unten=1.0):
    """Zwei Pfosten, Bretterwand dazwischen, kleines Schindeldach."""
    for s in (-1, 1):
        x = s * (breite / 2 + 0.05)
        if kaputt and s > 0:
            m.kantholz((x, 0, 0), (x, 0, hoehe * 0.6), 0.1, 0.1, "holz_alt", oben=(0, -1, 0), bruch=1)
        else:
            m.kantholz((x, 0, -0.1), (x, 0, hoehe), 0.1, 0.1, "holz_alt", oben=(0, -1, 0))
    props.bretterwand(m, breite, brett_h, 5, M((0, 0.0, unten + brett_h / 2)), "holz",
                      fehlt=(4,) if kaputt else (), bruch={0: (1, breite * 0.6)} if kaputt else None)
    m.kantholz((-breite / 2 - 0.12, -0.03, unten - 0.03), (breite / 2 + 0.12, -0.03, unten - 0.03), 0.06, 0.06, "holz_alt",
               oben=(0, 0, 1))
    if not kaputt:
        for s in (-1, 1):   # Satteldächlein
            m.brett(breite + 0.4, 0.3, 0.025, M((0, s * 0.13, hoehe + 0.06), (s * -30, 0, 0)), "schindeln", biegen=0.0)
    else:
        m.brett(breite * 0.7, 0.3, 0.025, M((-0.2, -0.13, hoehe * 0.6 + 0.02), (30, -18, 0)), "schindeln", bruch=1)


def anschlagtafel(m, kaputt):
    """Stadt-Aufgabentafel: 1,6 m breite Bretterwand mit Zetteln und Dächlein (Grundfläche 2 x 1)."""
    tafel_geruest(m, kaputt, 1.6)
    zettel(m, -0.75, 0.75, 1.05, 1.95, -0.015, 9, kaputt)


def fraktionstafel(m, kaputt):
    """Fraktionstafel: breite Tafel mit sechs Feldern (eins je Fraktion), darüber je ein Wimpel."""
    breite = 1.8
    tafel_geruest(m, kaputt, breite, hoehe=2.6, brett_h=1.1)
    for i in range(6):
        x0 = -breite / 2 + i * breite / 6
        if i:
            m.kantholz((x0, -0.025, 1.0), (x0, -0.025, 2.1), 0.03, 0.02, "holz_alt", oben=(0, -1, 0))
        zettel(m, x0 + 0.02, x0 + breite / 6 - 0.02, 1.1, 1.95, -0.02, 2, kaputt)
        if kaputt and i in (1, 4):
            continue
        xm = x0 + breite / 12
        punkte = [[(xm - 0.1, -0.06, 2.25), (xm + 0.1, -0.06, 2.25)], [(xm - 0.09, -0.065, 2.05), (xm + 0.09, -0.065, 2.05)],
                  [(xm, -0.07, 1.92 if not kaputt else 2.0), (xm + 0.001, -0.07, 1.92 if not kaputt else 2.0)]]
        m.teil(flaeche(punkte, 0.004), "stoff", None)
    m.kantholz((-breite / 2, -0.06, 2.27), (breite / 2, -0.06, 2.27), 0.03, 0.03, "holz_alt", oben=(0, 0, 1))


# ======================================================================== Markt

def marktstand(m, kaputt):
    """Marktstand 2 x 2 m: vier Pfosten, Verkaufstheke vorne, Stoffdach, Kisten und Körbe."""
    b, t = 1.9, 1.7
    h_vorne, h_hinten = 2.3, 2.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            h = h_vorne if sy < 0 else h_hinten
            if kaputt and sx > 0 and sy < 0:
                m.kantholz((sx * b / 2, sy * t / 2, 0), (sx * b / 2, sy * t / 2, 1.2), 0.09, 0.09, "holz_alt", oben=(0, -1, 0), bruch=1)
                continue
            m.kantholz((sx * b / 2, sy * t / 2, -0.05), (sx * b / 2, sy * t / 2, h), 0.09, 0.09, "holz_alt", oben=(0, -1, 0))
    # Theke
    props.bretterwand(m, b - 0.1, 0.8, 4, M((0, -t / 2 + 0.05, 0.42)), "holz", fehlt=(1,) if kaputt else ())
    m.brett(b + 0.1, 0.45, 0.04, M((0, -t / 2 + 0.2, 0.86)), "holz" if not kaputt else "holz_alt",
            bruch=1 if kaputt else 0)
    # Stoffdach (zwei Bahnen gestreift durch Versatz), hängt leicht durch
    nx, ny = 8, 6
    def loch(i, j):
        return kaputt and 2 <= i <= 4 and 3 <= j <= 6
    gitter = []
    for i in range(ny + 1):
        v = i / ny
        y = -t / 2 - 0.2 + (t + 0.3) * v
        z0 = h_vorne + 0.05 + (h_hinten - h_vorne) * v
        gitter.append([(-b / 2 - 0.1 + (b + 0.2) * j / nx, y, z0 - 0.06 * math.sin(math.pi * j / nx) * math.sin(math.pi * v))
                       for j in range(nx + 1)])
    m.teil(flaeche(gitter, 0.006, loch), "stoff", None)
    # Volant vorne
    m.teil(flaeche([[(-b / 2 - 0.1 + (b + 0.2) * j / nx, -t / 2 - 0.2, h_vorne + 0.05) for j in range(nx + 1)],
                    [(-b / 2 - 0.1 + (b + 0.2) * j / nx, -t / 2 - 0.21, h_vorne - 0.15 - 0.03 * (j % 2)) for j in range(nx + 1)]],
                   0.005), "stoff", None)
    # Ware: Kisten hinten, Körbe/Säcke auf der Theke
    for x in (-0.55, 0.35):
        G0 = m.G; m.G = M((x, t / 2 - 0.4, 0), (0, 0, m.rnd.uniform(-10, 10))) @ M(skal=0.7)
        props.kiste(m, kaputt and x > 0); m.G = G0
    for x in (-0.6, 0.0, 0.55):
        if kaputt and x == 0.0:
            continue
        sack = drehkoerper([(0.0, 0.0), (0.13, 0.02), (0.16, 0.12), (0.12, 0.25), (0.05, 0.3)], 10)
        m.teil(sack, "stoff", M((x, -t / 2 + 0.2, 0.88)))


def brunnen(m, kaputt):
    """Ziehbrunnen: runder Steinkranz (r 0,8), zwei Stützen mit Dach, Welle mit Seil und Eimer."""
    n = 14
    for k in range(n):
        if kaputt and k in (2, 3):
            continue
        a = 2 * math.pi * k / n
        stein = klotz(m.rnd, 0.42, 0.25, 0.75, 0.015, 0.006, 0.4 if kaputt else 0.1)
        m.teil(stein, "stein", M((0.72 * math.cos(a), 0.72 * math.sin(a), 0.375), (0, 0, math.degrees(a) + 90)))
    m.teil(drehkoerper([(0.6, -0.4), (0.6, 0.35)], 16, oben_zu=False, unten_zu=False), "stein", None)
    m.teil(drehkoerper([(0.0, 0.3), (0.6, 0.3)], 16), "wasser", None)         # Wasserspiegel
    for s in (-1, 1):
        if kaputt and s > 0:
            m.kantholz((s * 0.78, 0, 0.6), (s * 0.78, 0, 1.4), 0.1, 0.1, "holz_alt", oben=(0, -1, 0), bruch=1)
            continue
        m.kantholz((s * 0.78, 0, 0.5), (s * 0.78, 0, 2.2), 0.1, 0.1, "holz_alt", oben=(0, -1, 0))
    if not kaputt:
        for s in (-1, 1):
            m.brett(1.9, 0.75, 0.03, M((0, s * 0.3, 2.33), (s * -35, 0, 0)), "schindeln", biegen=0.0)
        m.stab((-0.85, 0, 1.6), (0.85, 0, 1.6), 0.05, "holz_alt")
        m.seil([(0.1, 0, 1.6), (0.1, 0, 1.0)], 0.008)
        m.teil(drehkoerper([(0.1, 0.0), (0.12, 0.22)], 10, oben_zu=False), "holz", M((0.1, 0, 0.78)))
        m.stab((0.85, 0, 1.6), (1.05, 0, 1.6), 0.02, "eisen"); m.stab((1.05, 0, 1.6), (1.05, -0.2, 1.6), 0.015, "eisen")
    else:
        m.teil(drehkoerper([(0.1, 0.0), (0.12, 0.22)], 10, oben_zu=False), "holz", M((1.1, -0.4, 0.12), (90, 0, 30)))


# ======================================================================== Banner und Schrein

def banner(m, kaputt):
    """Fahnenmast 4,5 m mit Querstange und langem Banner (Farbe der Fraktion setzt das Spiel)."""
    h = 4.5
    m.teil(klotz(m.rnd, 0.5, 0.5, 0.3, 0.02, 0.004, 0.2), "stein", M((0, 0, 0.15)))
    if kaputt:
        m.stab((0, 0, 0.3), (0, 0, 2.4), 0.055, "holz_alt", r2=0.05)
        m.stab((0.2, -0.35, 0.05), (1.6, -0.9, 0.12), 0.05, "holz_alt")
        gitter = [[(0.4 + 0.3 * j, -0.6 - 0.1 * j, 0.04 + 0.01 * i) for j in range(5)] for i in range(2)]
        m.teil(flaeche([[(0.6 + 0.25 * j, -0.5 - 0.15 * i - 0.05 * j, 0.03) for j in range(5)] for i in range(4)], 0.004),
               "stoff", None)
        return
    m.stab((0, 0, 0.3), (0, 0, h), 0.055, "holz_alt", r2=0.045)
    m.teil(drehkoerper([(0.0, 0.0), (0.07, 0.04), (0.0, 0.14)], 10), "eisen", M((0, 0, h)))
    m.stab((-0.5, -0.08, h - 0.25), (0.5, -0.08, h - 0.25), 0.025, "holz_alt")
    nx, nz = 6, 12
    gitter = []
    for i in range(nz + 1):
        v = i / nz
        z = h - 0.28 - 2.2 * v
        zeile = []
        for j in range(nx + 1):
            u = j / nx
            x = -0.45 + 0.9 * u
            if v > 0.85:   # Schwalbenschwanz unten
                z_j = z + (0.25 * (1 - abs(2 * u - 1))) * (v - 0.85) / 0.15
            else:
                z_j = z
            zeile.append((x, -0.1 - 0.03 * math.sin(math.pi * u) * v - 0.02 * math.sin(3 * v + u), z_j))
        gitter.append(zeile)
    m.teil(flaeche(gitter, 0.005), "stoff", None)


def schrein(m, kaputt):
    """Schrein (Wiederbelebung): Stufensockel 2 x 2, Stele mit Zahr-Kristall, Kerzenschalen."""
    m.teil(klotz(m.rnd, 2.0, 2.0, 0.2, 0.02, 0.006, 0.3 if kaputt else 0.05), "stein", M((0, 0, 0.1)))
    m.teil(klotz(m.rnd, 1.3, 1.3, 0.2, 0.02, 0.006, 0.3 if kaputt else 0.05), "stein", M((0, 0, 0.3)))
    hoehe = 1.6 if not kaputt else 0.9
    stele = klotz(m.rnd, 0.5, 0.4, hoehe, 0.03, 0.008, 0.5 if kaputt else 0.1)
    m.teil(stele, "stein", M((0, 0.1, 0.4 + hoehe / 2)))
    if kaputt:
        m.teil(klotz(m.rnd, 0.5, 0.4, 0.6, 0.03, 0.008, 0.6), "stein", M((0.7, -0.5, 0.25), (80, 0, 30)))
        m.teil(basis.brocken(m.rnd, 0.08, 0.06, 0.12, 0.2, 1), "kristall", M((0.3, -0.7, 0.45)))
        return
    m.teil(klotz(m.rnd, 0.62, 0.52, 0.08, 0.02, 0.004, 0.0), "stein", M((0, 0.1, 0.4 + hoehe + 0.04)))
    kristall = drehkoerper([(0.0, 0.0), (0.12, 0.18), (0.1, 0.45), (0.0, 0.62)], 6)
    m.teil(kristall, "kristall", M((0, 0.1, 0.48 + hoehe)))
    for sx in (-1, 1):
        schale = drehkoerper([(0.02, 0.0), (0.12, 0.05), (0.13, 0.1)], 10, oben_zu=False)
        m.teil(schale, "eisen", M((sx * 0.5, -0.45, 0.4)))
        m.teil(drehkoerper([(0.0, 0.0), (0.03, 0.0), (0.025, 0.1), (0.0, 0.12)], 8), "glut", M((sx * 0.5, -0.45, 0.45)))


def kristall_sockel(m, kaputt):
    """Arkanes Sanktum: schwebender Zahr-Kristall über einem runden Steinsockel mit eisernen Bügeln."""
    m.teil(drehkoerper([(0.55, 0.0), (0.55, 0.15), (0.4, 0.2), (0.35, 0.8), (0.45, 0.9), (0.45, 1.0), (0.0, 1.0)], 12),
           "stein", None)
    if kaputt:
        m.teil(drehkoerper([(0.0, 0.0), (0.14, 0.2), (0.0, 0.42)], 5), "kristall", M((0.6, -0.3, 0.1), (70, 0, 20)))
        return
    m.teil(drehkoerper([(0.0, 0.0), (0.17, 0.3), (0.12, 0.7), (0.0, 0.95)], 5), "kristall", M((0, 0, 1.25)))
    for k in range(3):
        a = 2 * math.pi * k / 3
        m.teil(rohr([(0.42 * math.cos(a), 0.42 * math.sin(a), 0.95), (0.4 * math.cos(a), 0.4 * math.sin(a), 1.5),
                     (0.18 * math.cos(a), 0.18 * math.sin(a), 1.9)], 0.018, 6), "eisen", None)


# ======================================================================== Werkhöfe

def amboss(m, kaputt):
    """Amboss auf einem Baumstumpf."""
    m.teil(rundholz(0.3, 0.55, 12, 1, 0.33), "holz_alt", basis.ausrichten((0, 0, 0), (0, 0, 0.55)), uv="zyl", r=0.3)
    if kaputt:
        m.teil(quader(0.5, 0.18, 0.2, fase=0.02), "eisen", M((0.5, -0.3, 0.1), (0, 0, 40)))
        return
    m.teil(quader(0.36, 0.2, 0.1, fase=0.01), "eisen", M((0, 0, 0.6)))
    m.teil(quader(0.22, 0.14, 0.12, fase=0.01), "eisen", M((0, 0, 0.71)))
    m.teil(quader(0.55, 0.18, 0.1, fase=0.012), "eisen", M((0.03, 0, 0.82)))
    m.teil(drehkoerper([(0.075, 0.0), (0.0, 0.25)], 8), "eisen", M((0.3, 0, 0.82), (0, 90, 0)))
    m.stab((-0.15, -0.25, 0.56), (0.2, -0.25, 0.6), 0.015, "holz")          # Hammer
    m.teil(quader(0.06, 0.06, 0.1, fase=0.005), "eisen", M((0.22, -0.25, 0.6)))


def esse(m, kaputt):
    """Schmiedeesse 1,6 x 1,2 m: gemauerter Herd mit Glut, Rauchfang und Kamin, Blasebalg seitlich."""
    b, t = 1.6, 1.2
    for x0, x1, y0, y1 in ((-b / 2, b / 2, -t / 2, t / 2),):
        for z in (0.2, 0.55):
            for i in range(4):
                x = x0 + (i + 0.5) * b / 4
                m.teil(klotz(m.rnd, b / 4 - 0.02, t, 0.33, 0.015, 0.006, 0.3 if kaputt else 0.05), "stein",
                       M((x + (0.1 if z > 0.3 else 0), 0, z)))
    m.teil(quader(b - 0.3, t - 0.3, 0.06), "asche", M((0, 0, 0.74)))
    if not kaputt:
        m.teil(basis.brocken(m.rnd, 0.35, 0.25, 0.06, 0.25, 2), "glut", M((0, -0.05, 0.78)))
    # Rauchfang: Pyramidenstumpf aus Stein, Kamin
    h0 = 1.7
    rf = bmesh.new()
    unten = [rf.verts.new(p) for p in ((-b / 2, -t / 2, 0), (b / 2, -t / 2, 0), (b / 2, t / 2, 0), (-b / 2, t / 2, 0))]
    oben = [rf.verts.new(p) for p in ((-0.3, -0.05, 0.8), (0.3, -0.05, 0.8), (0.3, 0.45, 0.8), (-0.3, 0.45, 0.8))]
    for k in range(4):
        rf.faces.new((unten[k], unten[(k + 1) % 4], oben[(k + 1) % 4], oben[k]))
    bmesh.ops.solidify(rf, geom=rf.faces[:], thickness=0.08)
    if kaputt:
        bmesh.ops.delete(rf, geom=[v for v in rf.verts if v.co.x > 0.2], context="VERTS")
    m.teil(rf, "stein", M((0, 0, h0)))
    if not kaputt:
        m.teil(klotz(m.rnd, 0.6, 0.5, 1.6, 0.02, 0.006, 0.05), "stein", M((0, 0.2, h0 + 0.8 + 0.8)))
    for s in (-1, 1):
        m.kantholz((s * (b / 2 - 0.06), -t / 2 + 0.06, 0.9), (s * (b / 2 - 0.06), -t / 2 + 0.06, h0), 0.1, 0.1, "holz_alt",
                   oben=(0, -1, 0), bruch=1 if kaputt and s > 0 else 0)
    # Blasebalg
    balg = drehkoerper([(0.0, 0.0), (0.22, 0.05), (0.25, 0.25), (0.05, 0.55)], 8)
    m.teil(balg, "stoff" if not kaputt else "holz_verkohlt", M((b / 2 + 0.3, 0.1, 0.7), (0, -90, 0)) @ M(skal=0.9))
    m.stab((b / 2 + 0.25, 0.1, 0.7), (b / 2 - 0.05, 0.1, 0.72), 0.03, "eisen")


def schmelzofen(m, kaputt):
    """Schmelzofen: runder Schachtofen aus Stein (1,3 m), Glut im Abstich, Tiegel davor."""
    hoehe = 2.4 if not kaputt else 1.3
    profil = [(0.65, 0.0), (0.65, 0.4), (0.55, hoehe * 0.6), (0.38, hoehe), (0.3, hoehe)]
    ofen = drehkoerper(profil, 14, oben_zu=False)
    m.teil(ofen, "stein", None, uv="zylz", r=0.6)
    m.teil(drehkoerper([(0.3, hoehe - 0.3), (0.3, hoehe), (0.0, hoehe - 0.3)], 12, oben_zu=False), "stein", None)
    for k in range(14):   # Steinbänder
        a = 2 * math.pi * (k + 0.5) / 14
        if kaputt and k in (4, 5, 6):
            continue
        m.teil(klotz(m.rnd, 0.3, 0.12, 0.2, 0.01, 0.006, 0.2), "stein",
               M((0.66 * math.cos(a), 0.66 * math.sin(a), 0.2), (0, 0, math.degrees(a) + 90)))
    m.teil(quader(0.35, 0.1, 0.3, fase=0.02), "glut" if not kaputt else "asche", M((0, -0.62, 0.35)))
    m.teil(drehkoerper([(0.0, 0.0), (0.14, 0.02), (0.16, 0.18)], 10, oben_zu=False), "eisen", M((0, -0.95, 0.0)))
    m.teil(basis.brocken(m.rnd, 0.12, 0.12, 0.04, 0.2, 1), "glut" if not kaputt else "asche", M((0, -0.95, 0.12)))


def werkbank(m, kaputt):
    """Werkbank 2,0 x 0,8 m mit Schraubstock, Werkzeugleiste und Hobelspänen."""
    b, t, h = 2.0, 0.8, 0.85
    for sx in (-1, 1):
        for sy in (-1, 1):
            if kaputt and sx > 0 and sy < 0:
                continue
            m.kantholz((sx * (b / 2 - 0.1), sy * (t / 2 - 0.08), 0), (sx * (b / 2 - 0.1), sy * (t / 2 - 0.08), h - 0.08),
                       0.08, 0.08, "holz_alt", oben=(0, -1, 0))
        m.kantholz((sx * (b / 2 - 0.1), -t / 2 + 0.08, 0.2), (sx * (b / 2 - 0.1), t / 2 - 0.08, 0.2), 0.06, 0.06, "holz_alt",
                   oben=(0, 0, 1))
    for i in range(3):
        m.brett(b, t / 3 - 0.01, 0.07, M((0, -t / 3 + i * t / 3, h - 0.035)) if not (kaputt and i == 0)
                else M((0.2, -t / 3, h - 0.18), (8, 12, 0)), "holz", biegen=0.0, bruch=1 if kaputt and i == 0 else 0)
    m.brett(b - 0.3, t - 0.2, 0.025, M((0, 0, 0.26)), "holz_alt", biegen=0.0)
    if kaputt:
        return
    m.teil(quader(0.14, 0.18, 0.12, fase=0.01), "eisen", M((-b / 2 + 0.15, -t / 2 + 0.05, h + 0.06)))
    m.stab((-b / 2 + 0.15, -t / 2 - 0.08, h + 0.06), (-b / 2 + 0.15, -t / 2 + 0.15, h + 0.06), 0.012, "eisen")
    m.kantholz((-0.6, t / 2 - 0.02, h), (0.6, t / 2 - 0.02, h + 0.5), 0.12, 0.02, "holz_alt", oben=(0, -1, 0))
    m.kantholz((-0.6, t / 2 - 0.02, h + 0.5), (0.6, t / 2 - 0.02, h + 0.5), 0.12, 0.02, "holz_alt", oben=(0, -1, 0))
    for i in range(5):   # Werkzeuge an der Leiste
        x = -0.45 + i * 0.22
        m.stab((x, t / 2 - 0.05, h + 0.48), (x, t / 2 - 0.05, h + 0.2), 0.012, "holz")
        m.teil(quader(0.05 if i % 2 else 0.02, 0.015, 0.07, fase=0.003), "eisen", M((x, t / 2 - 0.05, h + 0.17)))
    m.teil(quader(0.35, 0.07, 0.06, fase=0.008), "holz", M((0.4, -0.1, h + 0.03)))          # Hobel
    m.teil(quader(0.5, 0.12, 0.025), "holz", M((-0.2, 0.15, h + 0.0125), (0, 0, 10)))    # Werkstück


def gerbrahmen(m, kaputt):
    """Gerberrahmen 1,8 x 2 m: Holzrahmen, darin eine aufgespannte Haut (Schnüre an den Rändern)."""
    b, h = 1.6, 1.8
    for s in (-1, 1):
        m.kantholz((s * b / 2, 0, -0.05), (s * b / 2, 0, h + 0.1), 0.08, 0.08, "holz_alt", oben=(0, -1, 0),
                   bruch=1 if kaputt and s > 0 else 0)
        m.kantholz((s * b / 2, -0.4, 0), (s * b / 2, 0, 1.0), 0.06, 0.06, "holz_alt", oben=(1, 0, 0))   # Stütze
    for z in (0.25, h):
        if kaputt and z == h:
            continue
        m.kantholz((-b / 2 - 0.05, 0, z), (b / 2 + 0.05, 0, z), 0.07, 0.07, "holz_alt", oben=(0, 0, 1))
    nx, nz = 8, 10
    gitter = []
    for i in range(nz + 1):
        v = i / nz
        zeile = []
        for j in range(nx + 1):
            u = j / nx
            rand = 0.12 + 0.06 * math.sin(7 * v + 3 * u)        # unregelmäßiger Umriss der Haut
            x = (-b / 2 + rand + (b - 2 * rand) * u) * (0.85 + 0.15 * math.sin(math.pi * v))
            z = 0.4 + (h - 0.55) * v
            if kaputt:
                z = 0.4 + (h - 0.55) * v * 0.7 - 0.15 * (1 - u)
            zeile.append((x, 0.02 * math.sin(math.pi * u) * math.sin(math.pi * v), z))
        gitter.append(zeile)
    m.teil(flaeche(gitter, 0.006), "stoff", None)
    if not kaputt:
        for k in range(6):
            v = (k + 0.5) / 6
            z = 0.4 + (h - 0.55) * v
            for s in (-1, 1):
                m.seil([(s * b / 2, 0, z), (s * (b / 2 - 0.14), 0, z)], 0.005, 4)


def webstuhl(m, kaputt):
    """Webstuhl 1,6 x 1,2 m: Rahmen, Kettfäden, Warenbaum mit gewebtem Stoff, Sitzbank."""
    b, t, h = 1.5, 1.0, 1.7
    for sx in (-1, 1):
        for sy in (-1, 1):
            hh = h if sy > 0 else 0.9
            if kaputt and sx > 0 and sy > 0:
                hh = 1.0
            m.kantholz((sx * b / 2, sy * t / 2, 0), (sx * b / 2, sy * t / 2, hh), 0.08, 0.08, "holz_alt", oben=(0, -1, 0),
                       bruch=1 if kaputt and sx > 0 and sy > 0 else 0)
        m.kantholz((sx * b / 2, -t / 2, 0.85), (sx * b / 2, t / 2, 0.85), 0.07, 0.07, "holz_alt", oben=(0, 0, 1))
    m.stab((-b / 2, t / 2, h - 0.1), (b / 2, t / 2, h - 0.1), 0.05, "holz")            # Kettbaum
    m.stab((-b / 2, -t / 2 + 0.05, 0.82), (b / 2, -t / 2 + 0.05, 0.82), 0.06, "holz")   # Warenbaum
    for i in range(24):   # Kettfäden
        if kaputt and 8 <= i <= 15:
            continue
        x = -b / 2 + 0.15 + i * (b - 0.3) / 23
        m.seil([(x, t / 2, h - 0.1), (x, 0.0, 0.95), (x, -t / 2 + 0.05, 0.88)], 0.003, 3)
    m.teil(flaeche([[(-b / 2 + 0.15, -t / 2 + 0.05, 0.88), (b / 2 - 0.15, -t / 2 + 0.05, 0.88)],
                    [(-b / 2 + 0.15, -0.15, 0.93), (b / 2 - 0.15, -0.15, 0.93)]], 0.004), "stoff", None)
    m.kantholz((-b / 2 + 0.1, -0.05, 1.05), (b / 2 - 0.1, -0.05, 1.05), 0.05, 0.08, "holz", oben=(0, 0, 1))   # Lade
    m.brett(1.0, 0.3, 0.05, M((0, -t / 2 - 0.45, 0.45)), "holz_alt")                   # Bank
    for sx in (-1, 1):
        m.kantholz((sx * 0.4, -t / 2 - 0.45, 0), (sx * 0.4, -t / 2 - 0.45, 0.43), 0.05, 0.25, "holz_alt", oben=(0, -1, 0))


def bottich(m, kaputt):
    """Färbebottich: niedriges Holzfass (r 0,5) mit Farbbrühe, Rührstab."""
    bm = drehkoerper([(0.45, 0.0), (0.5, 0.35), (0.5, 0.6)], 18, oben_zu=False)
    m.teil(bm, "holz", None, uv="zylz", r=0.5)
    for z in (0.12, 0.48):
        m.teil(drehkoerper([(0.47 + 0.07 * z, z - 0.03), (0.475 + 0.07 * z, z + 0.03)], 18, False, False), "eisen", None)
    if kaputt:
        m.teil(drehkoerper([(0.0, 0.05), (0.42, 0.05)], 14), "asche", None)
        return
    m.teil(drehkoerper([(0.0, 0.5), (0.49, 0.5)], 18), "wasser", None)
    m.stab((0.1, 0.0, 0.4), (0.45, -0.25, 1.2), 0.02, "holz")


def steinblock(m, kaputt):
    """Rohblock des Steinmetzen auf zwei Kanthölzern, eine Seite schon behauen."""
    for x in (-0.35, 0.35):
        m.kantholz((x, -0.4, 0.06), (x, 0.4, 0.06), 0.12, 0.12, "holz_alt", oben=(0, 0, 1))
    if kaputt:
        for k in range(3):
            m.teil(basis.brocken(m.rnd, 0.25, 0.2, 0.18, 0.2, 2), "stein", M((m.rnd.uniform(-0.4, 0.4), m.rnd.uniform(-0.3, 0.3), 0.3)))
        return
    m.teil(klotz(m.rnd, 1.1, 0.7, 0.7, 0.02, 0.025, 0.5), "stein", M((0, 0, 0.12 + 0.35)))
    m.teil(klotz(m.rnd, 0.5, 0.4, 0.4, 0.01, 0.003, 0.0), "stein", M((0.9, -0.2, 0.2), (0, 0, 15)))
    m.stab((0.6, -0.5, 0.02), (0.85, -0.55, 0.03), 0.012, "eisen")


def kochstelle(m, kaputt):
    """Küche: gemauerte Feuerstelle mit Kessel am Dreibein, Schneidbrett daneben."""
    for k in range(10):
        a = 2 * math.pi * k / 10
        m.teil(klotz(m.rnd, 0.25, 0.2, 0.2, 0.01, 0.006, 0.2), "stein", M((0.5 * math.cos(a), 0.5 * math.sin(a), 0.1),
                                                                         (0, 0, math.degrees(a) + 90)))
    m.teil(drehkoerper([(0.0, 0.01), (0.42, 0.01)], 12), "asche", None)
    if not kaputt:
        m.teil(basis.brocken(m.rnd, 0.22, 0.2, 0.06, 0.25, 2), "glut", M((0, 0, 0.05)))
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        if kaputt and k == 0:
            continue
        m.stab((0.6 * math.cos(a), 0.6 * math.sin(a), 0), (0, 0, 1.3), 0.025, "holz_alt")
    kessel = drehkoerper([(0.0, 0.0), (0.2, 0.03), (0.28, 0.18), (0.26, 0.34), (0.25, 0.36)], 14, oben_zu=False)
    if kaputt:
        m.teil(kessel, "eisen", M((0.8, -0.5, 0.25), (95, 0, 20)))
        return
    m.teil(kessel, "eisen", M((0, 0, 0.45)))
    m.teil(drehkoerper([(0.0, 0.76), (0.25, 0.76)], 14), "asche", None)
    m.seil([(0, 0, 1.3), (0, 0, 0.82)], 0.008)
    m.teil(drehkoerper([(0.0, 0.0), (0.27, 0.0), (0.27, 0.02)], 14, oben_zu=False), "eisen", M((0, 0, 0.8)))


def regal(m, kaputt):
    """Lagerregal 2 x 0,6 x 2 m mit Kisten, Säcken und Fässchen."""
    b, t, h = 2.0, 0.6, 2.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.kantholz((sx * (b / 2 - 0.04), sy * (t / 2 - 0.04), 0), (sx * (b / 2 - 0.04), sy * (t / 2 - 0.04), h),
                       0.07, 0.07, "holz_alt", oben=(0, -1, 0), bruch=1 if kaputt and sx > 0 and sy < 0 else 0)
    for i, z in enumerate((0.15, 0.75, 1.35, 1.95)):
        if kaputt and i == 2:
            m.brett(b * 0.6, t, 0.03, M((0.3, 0, z - 0.4), (0, 25, 0)), "holz_alt", bruch=1)
            continue
        m.brett(b, t, 0.03, M((0, 0, z)), "holz_alt", biegen=0.0)
        if i == 3:
            continue
        for x in (-0.6, 0.0, 0.6):
            if m.rnd.random() < (0.5 if kaputt else 0.25):
                continue
            art = m.rnd.choice(["kiste", "sack", "faesschen"])
            if art == "kiste":
                G0 = m.G; m.G = M((x, 0.02, z + 0.015), (0, 0, m.rnd.uniform(-8, 8))) @ M(skal=0.6)
                props.kiste(m, False); m.G = G0
            elif art == "sack":
                m.teil(drehkoerper([(0.0, 0.0), (0.16, 0.03), (0.2, 0.15), (0.14, 0.32), (0.05, 0.38)], 10), "stoff",
                       M((x, 0, z + 0.015)))
            else:
                m.teil(drehkoerper([(0.15, 0.0), (0.19, 0.2), (0.15, 0.4)], 12), "holz", M((x, 0, z + 0.015)), uv="zylz", r=0.18)


MODELLE = {"anschlagtafel": anschlagtafel, "fraktionstafel": fraktionstafel, "marktstand": marktstand,
           "brunnen": brunnen, "banner": banner, "schrein": schrein, "kristall_sockel": kristall_sockel,
           "amboss": amboss, "esse": esse, "schmelzofen": schmelzofen, "werkbank": werkbank, "gerbrahmen": gerbrahmen,
           "webstuhl": webstuhl, "bottich": bottich, "steinblock": steinblock, "kochstelle": kochstelle, "regal": regal}


if __name__ == "__main__":
    props.hauptprogramm(MODELLE)
