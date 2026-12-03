# Props und Haus-Baukasten

Alle Modelle entstehen per Blender-Skript, jedes **heil** und **kaputt** (`<name>.glb`, `<name>_kaputt.glb`).
Maße in Metern, Boden bei y = 0, Vorderseite zeigt in Godot nach +z (in Blender nach -y).

## Benutzen
`Prop.new()` bzw. ein Node3D mit `prop.gd` in die Szene setzen und im Inspector wählen:

| Feld | Bedeutung |
|---|---|
| `modell` | Name ohne `_kaputt`, z. B. `kiste`, `zelt`, `wand_fenster` |
| `kaputt` | kaputte Variante |
| `kollision` | statischer Körper (kleine Props: konvexe Hülle, sonst genaue Form) |
| `licht` | flackerndes Licht an Glut und Kerzen (Lagerfeuer, Laternen) |

Ansehen: `test/galerie.tscn` öffnen und mit **F6** starten (vorne heil, dahinter kaputt;
am Ende ein Fachwerk-Beispiel mit Außenecke; Pfeiltasten drehen/fahren, Mausrad Zoom, N Tag/Nacht).

## Inhalt
**Vorratsbehälter** (`blender/behaelter.py`) stehen an den POIs und geben Vorräte und mit Glück Zusatzmaterialien.
Hier heißt die `kaputt`-Fassung „geplündert“: offen und leer, nach einem Spieltag wird der Behälter wieder voll.
vorratskiste (Dorf), versorgungswagen (Militärlager), grubenlore (Mine), fischerkorb (Strand), schatzkiste_klein (Burg).

**Lager und Dorf** (`blender/props.py`): kiste, fass, stuhl, hocker, tisch, bank, zaun (2 m, Pfosten bei x = -1),
palisade (2 m), zelt, lagerfeuer, karren, laterne (Ring zum Aufhängen 0,30 m über dem Boden), laternenpfahl,
saeule, mauer (3 m), bogen.

**Deko** (`blender/deko.py`), nicht interagierbar: stuhl_armlehne, stuhl_brett, tisch_rund, tisch_lang (2,4 m), krug, humpen, kochtopf
(Kessel mit Pfännchen), buecher, wandfackel (Ursprung an der Wand, ragt nach -y), haengelampe (Ursprung am Deckenhaken, hängt 0,8 m),
kerzen, kerzenstaender, grabstein, brunnen, trainingspuppe, zielscheibe, amboss, waffenstaender, ruestungsstaender.

**Taverne** (`blender/taverne.py`): bett (Kopfende +y), strohlager, truhe, schrank, regal (mit Geschirr), geschirr (Gedeck), flaschen,
feuerstelle (mit Kesselgalgen), teppich (2 x 1,4 m, Textur `teppich` = ganzes Bild), zapffass (liegend auf dem Bock, Hahn bei +x).

**Friedhof** (`blender/friedhof.py`): gruft (2,4 x 3 m; kaputt = nur die Gittertür ausgeschlagen), holzkreuz (nur das Kreuz),
grabkreuz (Kreuz mit Erdhügel; kaputt = aufgewühltes Loch mit Sargbrettern, als wäre jemand herausgekommen),
eisenzaun (2 m, Pfosten bei x = -1 wie zaun), saeule_liegend, knochenhaufen, schaedel (nur heil: Modellfunktion mit `nur_heil = True`).
Der Schädel ist ein Abstandsfeld (Marching Cubes) und braucht `pip install scikit-image`.

**Küche und Vorrat** (`blender/kueche.py`, kaputt = angefressen, geplündert, verdorben): brotlaib (Schneidbrett), kaeselaib,
wurststange (Ursprung = Deckenhaken, hängt 0,42 m tief), kraeuterbuendel (Wandleiste, Ursprung auf der Wand, ragt nach -y), mehlsack, gemuesekorb.
Neue einfarbige Materialien: brot, brot_innen, kaese, kaese_innen, wurst, kraut_trocken, kraut_welk, lavendel, knoblauch, mehl, karotte, kohl, zwiebel, faul, schimmel.

**Werkstätten** (`blender/werkstaetten.py`): schleifstein (mit Wassertrog), werkbank (Hobelbank mit Werkzeug), holzstapel (Holzlege mit Schwellen, Seitenrahmen und Pultdach, Hackklotz und Axt),
webstuhl (mit Bank), gerberrahmen (eingeschnürte Haut, Bottich), wassertrog. Neue Materialien haut, wasser (durchsichtig wie glas).

**Dorf und Straße** (`blender/dorf.py`): marktstand (Plane, Ware), wegweiser, pranger (auf Podest), brennholzstapel (Rundhölzer),
heuballen, schubkarre, huehnerkaefig, futtertrog.

**Lager und Militär** (`blender/militaer.py`): banner_weiss|blau|schwarz|gruen|rot|gelb (Fraktionsbanner New Light, Eternal Wrath,
Deaths Dance, Archo's Legacy, Sentinels, Obex mit einfachem Wappen; kaputt = Stange gebrochen, Banner zerrissen am Boden), spanische_reiter,
pfeilbuendel, ruestungsstapel, feldbett, kartentisch. Materialien fahne_* und papier.

**Mine und Strand** (`blender/mine_strand.py`): stuetzbalken (Türstock), schienen (2 m, Spur 0,6 m), erzhaufen, spitzhacke_fels,
ruderboot, steg (Deck bei z = 0,6, Pfähle bis -1,5 m), hummerkorb, fischgestell. Materialien erz, fisch, fisch_trocken.

**Burg und Kirche** (`blender/burg_kirche.py`): thron (auf Podest), wandteppich (Ursprung am Boden an der Wand, Textur teppich),
kronleuchter (Ursprung = Deckenhaken, 1,2 m tief), altar, kirchenbank, weihwasserbecken, statue (Heldin mit Schwert). Die Statue nimmt
Oberkörper und Kopf aus dem Charakter-Editor (`blender/statue_mensch.py` liest `charakter/daten` über `tools/ruestung/mensch_lesen.py`,
Arme per Knochengewichten auf den Schwertknauf gebeugt, Rumpf geglättet als Gewand, Augäpfel aus den Hilfskugeln, Haarkappe mit Knoten; braucht numpy und zstandard).

**Bruch-Helfer** (`blender/basis.py`, für alle Sets): `stab(..., bruch=±1|2)` bzw. `rundholz(..., bruch=…)` gibt Rundhölzern ein gesplittertes,
schräges Bruchende statt eines glatten Schnitts. `flaeche(gitter, dicke, loch_uv=risse([(u, v, r), …], streck, saat, kanten), fein=3)` schneidet
natürliche, ausgefranste Risse in Tücher und Häute (feines Raster, unregelmäßiger Rand, lose Inseln fallen weg). `ruhelage(bm)` legt ein loses
Bruchstück in seine stabile Lage auf dem Boden (tiefster Schwerpunkt). `drehkoerper(..., enden_zu=True)` schließt die Schnittflächen eines Teilstücks.
Regel für kaputte Modelle: Gefallenes liegt so, wie es die Schwerkraft hinlegen würde; was nicht gestützt ist, sackt bis zum Boden.

**Haus-Baukasten** (`blender/baukasten.py`). Regeln: 1-m-Raster (Stockwerkshöhe frei, Teile drehbar und überlappbar), alle Stoßflächen eben
und genau im Raster (damit Blueprints einrasten und beim späteren Backen verdeckte Flächen entfernt werden können).

Wände (10 cm) und Balken (20 × 20 cm) liegen **mittig auf den Rasterlinien**. Ursprung jedes Teils ist sein
Anfangspunkt auf einem Rasterpunkt, von dort läuft es 1 oder 2 m entlang x; gedreht wird um diesen Punkt.

| Teil | Maße / Anschluss |
|---|---|
| `wand`, `wand_2x1`, `wand_1x1` | massiv, 2 × 2 m, 2 × 1 m (gedreht 1 × 2 m) und 1 × 1 m, 0,10 m dick, Putz |
| `balken_2m`, `balken_1m` | 20 × 20 cm für 2 bzw. 1 m von Rasterpunkt zu Rasterpunkt, je Ende 10 cm Überstand (2,2 bzw. 1,2 m lang). Waagerecht auf eine Wandkante, hochkant (90° um z) als Ständer |
| `strebe_2m` | Schräge über eine 2 × 2-Wand, Mittellinie von (0/0) nach (2/2) |

| `wand_tuer` + `tuer` | 2 × 2-Wand mit Öffnung 0,9 × 1,9 m (x 0,55..1,45) und Zarge; Türblatt 0,8 × 1,85 m mit **demselben Ursprung**, Angel bei x = 0,6 |
| `wand_fenster`, `wand_fenster_2x1`, `wand_fenster_1x1` | Fensterwände 2 × 2 (Fenster 0,8 × 0,8), 2 × 1 (1,0 × 0,6), 1 × 1 (0,6 × 0,6), mit Rahmen, Kreuz, Glas, Fensterbank vorne. Rahmen stecken 1 cm in der Wand (keine Fläche auf der Laibung, kein Flackern) |
| `wand_dreieck`, `wand_dreieck_1x1` | Giebel: Dreieck (0\|0), (b\|0), (b\|b); die Schräge liegt auf der Diagonale wie `strebe_2m`. Andere Seite: um 180° drehen |
| `boden_2x2`, `boden_1x1` | Dielen, x 0..b und z 0..-b, Oberkante 0,1 m über dem Rasterpunkt (bündig auf den Balken) |
| `dach_2x2`, `dach_2x1`, `dach_1x2`, `dach_1x1` | Dach 45°, Breite × Lauf: Traufe am Rasterpunkt, steigt nach -z bis zum First. Liegt auf den Balkenkanten, Enden senkrecht im Raster: zwei Seiten (eine um 180° gedreht) treffen sich am First genau |
| `dach_traufe`, `dach_first` | 0,5 m Dachüberstand an der Traufe (gleicher Ursprung wie das Dach), Firstabdeckung (Ursprung am First-Rasterpunkt) |
| `dach_ortgang_l/_r`, `dach_ortgang_1m_l/_r`, `dach_ecke_l/_r` | Seitlicher Überstand 0,5 m mit Windbrett (Lauf 2 oder 1 m) links (x -0,5..0) bzw. rechts (x 0..0,5) am Giebel, Ecke zwischen Traufe und Seite; Ursprung wie das Dach. Auf der Gegenseite (Dach um 180° gedreht) tauschen links und rechts |
| `dach_zier_l/_r` | Giebelzier am First über dem Ortgang: zwei gekreuzte Zierbretter mit Kopf und Firstkappe für den Überstand. Ursprung am First-Rasterpunkt wie `dach_first`. Die Windbretter enden am First senkrecht, die Zier deckt den Stoß ab |
| `dach_kehle_2x2`, `dach_kehle_1x1` | Kehle für die Innenecke eines L-Hauses: Ursprung an der inneren Traufecke, die Fläche steigt nach +x und -z zu den beiden Firsten (Höhe = max der beiden Richtungen). Andere Ecken durch Drehen um 90°, Spiegeln ist nie nötig. Die Traufüberstände der beiden Flügel kreuzen sich vor der Kehle von selbst |
| `dach_grat_2x2`, `dach_grat_1x1`, `dach_grat_traufe` | Grat für Außenecken und Walmdächer: Ursprung an der äußeren Traufecke, steigt nach +x und -z (Höhe = min), mit Gratbrett. `dach_grat_traufe` ist der 0,5 × 0,5-Überstand vor der Gratecke (gleicher Ursprung), daneben je ein `dach_traufe`. Beispiel: `data/gebaeude/eckhaus.json` (L-Haus mit Kehle innen, Grat außen) |

| `treppe_holz`, `treppe_stein` | 1 m breit, 2 m Lauf nach -z, 1 m hoch (5 Stufen à 20 × 40 cm), von Boden zu Boden; stapelbar |

### Variante Bretter (alt, windig) und Variante Stein (Keller, Sockel)

| Modell | Beschreibung |
|---|---|
| `bretter_2x2`, `bretter_2x1`, `bretter_1x1` | Senkrechte, verwitterte Bretter mit Lücken außen, zwei Querlatten innen. Gleiche Lage wie die Putzwände (mittig, y ±0,05), also gegeneinander austauschbar |
| `bretter_tuer` + `tuer_alt` | Türöffnung wie `wand_tuer` (passt auch `tuer`); `tuer_alt` ist das Türblatt aus altem Holz |
| `bretter_fenster` | Fensterloch 0,8 × 0,8 wie `wand_fenster`, grober Rahmen, offener Fensterladen außen |
| `bretter_dreieck`, `bretter_dreieck_1x1` | Giebel aus Brettern, Form wie `wand_dreieck` |
| `dach_bretter_2x2`, `_2x1`, `_1x2`, `_1x1` | Bretterdach 45° mit Lücken und Latten, gleiche Lage wie `dach_*` |
| `steinwand_2x2`, `_2x1`, `_1x1` | Bruchsteinmauer 0,30 m dick, mittig auf der Rasterlinie. Füllt nur das Feld **zwischen** zwei Rasterpunkten (x 0,15..b-0,15) |
| `steinpfeiler_2m`, `_1m` | 0,3 × 0,3 an einem Rasterpunkt. **An jeden Rasterpunkt, an dem eine Steinwand endet, gehört ein Pfeiler** (wie die Ständer beim Fachwerk). Steinlagen (0,25 m) laufen mit der Wand durch, nichts überlappt |
| `steinwand_tuer`, `steinwand_fenster` | Tür wie `wand_tuer` (Sturz aus einem langen Stein), vergittertes Kellerfenster 0,6 × 0,4 in einer 2 × 1-Wand |
| `steinboden_2x2`, `_1x1` | Steinplatten, Oberkante 0,1 m wie der Dielenboden (Keller) |
| `podest_stein` | Steinpodest 1 × 1 × 1 m (Oberkante 1,1 m = oberste Stufe/Sockelboden): Absatz vor der Tür, wenn die Treppe seitlich anliegt |
| `gelaender_1m_pfosten` | Holzgeländer 1 m (Handlauf 1 m über dem Boden, 0,1 m innen von der Rasterlinie) mit Pfosten am Ende, der halb über dem Rasterpunkt steht: beliebig oft aneinander |
| `gelaender_1m` | Endstück ohne Pfosten (x 0,05..0,95): stößt bündig an quer stehende Wände |
| `gelaender_ecke_rund` | Runde Außenecke ohne Pfosten um den Rasterpunkt, zwischen zwei Pfosten (Geländer läuft dann durch drei Rasterfelder) |
| `gelaender_pfosten` | Eckpfosten innen, 10 × 10 cm in der Ecke neben dem Rasterpunkt; Drehen um den Rasterpunkt wählt die Ecke |
| `gelaender_pfosten_mitte` | Pfosten auf dem Rasterpunkt: Anfang einer Reihe oder zweiter Pfosten einer Außenecke |
| `podest_holz` | Holzplattform 1 × 1 × 0,2 m, Oberkante 0,1 m über dem Rasterpunkt; auf Höhe 1 setzen, `balken_1m` hochkant als Stützen an die Ecken |

Keller: Steinwände 2 × 2 eine Etage tiefer (y -2), Pfeiler an jeden Rasterpunkt, Steinboden, Holztreppe nach oben, im Erdgeschossboden ein Loch lassen. Sockel (z. B. am Fluss): Steinwände 2 × 1 mit Pfeilern 1 m, das Fachwerkhaus 1 m höher darauf. Beispiele: `verlassene_huette.json`, `haus_am_fluss.json`, `haus_mit_keller.json`.

### Befestigung

| Modell | Beschreibung |
|---|---|
| `festung_stein_2m`, `festung_stein_1m` | Wehrmauer aus Bruchstein, 3 m hoch, 1 m dick: belegt eine Rasterreihe wie ein Boden (x 0..L, Tiefe nach -z), Außenseite bei z 0. Oben Steinplatten als Wehrgang (Oberkante 3 m). Alle Seiten verkleidet; an Ecken füllt ein 1-m-Stück die Eckzelle |
| `festung_holz_2m`, `festung_holz_1m` | Gleiche Maße als Holz-Erde-Mauer: Stämme außen und innen, Bohlen als Wehrgang |
| `bruestung_stein_05/10/15_2m/1m` | Steinbrüstung 0,3 m dick an der Außenkante, 0,5 / 1 / 1,5 m hoch (1,5 m mit Zinnen im 1-m-Takt), mit Abdeckplatten. Auf die Mauer setzen (y 3, gleicher Ursprung und gleiche Drehung wie die Mauer) |
| `bruestung_holz_05/10/15_2m/1m` | Holzbrüstung aus Stämmen mit Riegel innen, 1,5 m angespitzt wie eine Palisade |

Als Absturzsicherung an der Innenkante: Brüstung um 180° drehen und eine Zelle weiter setzen (Ursprung am anderen Ende der Innenkante). Beispiel: `befestigung.json`.

Tiefe läuft bei Boden, Dach und Treppe immer nach **-z** (von der Vorderseite einer ungedrehten Wand weg).

Weitere Vorlagen (Bauernhaus, Stadthaus mit Treppe, Walmdachhaus, Gasthaus, Ruine) erzeugt `baukasten_editor/beispiele.py` nach `data/gebaeude/`; danach `bauen.py` laufen lassen, damit sie im Baukasten auftauchen.
`baukasten_editor/dorf.py [heil alt ruine]` würfelt viele Dorfhäuser (Standard 14/10/10, feste Saat) nach `data/gebaeude/dorf_<heil|alt|ruine>_NN.json`: Fachwerk mit 1–3 Stockwerken, Sattel-/Walmdach, Steinsockel mit Podest und Seitentreppe, Keller, Holzterrasse mit Geländer; alte Häuser aus Brettern; Ruinen mit eingestürzten Dächern und Obergeschossen (schwebende Balken und Wände über kaputten Feldern werden entfernt). Das Feld `gruppe` sortiert die Vorlagen im Baukasten.

**Stadt** (`blender/stadt_props.py`, je heil + kaputt): anschlagtafel, fraktionstafel, banner, schrein, kristall_sockel
und die Werkstatt-Stationen esse, schmelzofen, gerbrahmen, bottich, steinblock, kochstelle (Material `kristall`). Amboss, Brunnen, Marktstand, Regal, Webstuhl und Werkbank nutzen die Modelle aus den Deko-/Dorf-/Taverne-/Werkstatt-Sets.
Dazu im Baukasten `balken_3m` (Ständer für 3-m-Stockwerke).
`baukasten_editor/stadt.py` baut die Pflichtgebäude jeder Stadt als Vorlagen `data/gebaeude/stadt_*.json` (Gruppen „Stadt“ und „Stadt: Werkhof“):
Rathaus, Gasthaus (Küche, Terrasse), Marktplatz, Auktionshaus, Fraktionshaus, Fraktions- und Aufgabentafel, Stadtlager, Schrein, Wache, 4 kaufbare Wohnhäuser
und 7 Werkhöfe (Schmiede, Holz, Gerberei, Weberei, Steinmetz, Juwelier, Arkanes Sanktum). Stockwerke 3 m, Treppen an der Rückwand.
Seit 3.12. sind alle Gebäude mindestens 8 × 8 m (Schmiede 10 × 8), dazu 8 Wohnhäuser (8 × 8 bis 12 × 8, drei L-förmig) und `stadt_tor_holz`:
`torhaus_holz` (Modul in `baukasten.py`) belegt 8 m einer `festung_holz`-Mauerreihe (z 0..-1, außen +z), Türme 2 × 3 m (ragen 1 m vor und hinter die Mauer, 4,5 m hoch),
Durchfahrt x 2..6 mit Wehrgang auf 3 m und offenen Torflügeln nach innen.
Das Feld `funktion` (z. B. `gasthaus`, `lager`, `schrein`) sagt dem Spiel später, wofür das Gebäude da ist; Station-Props tragen `station` mit der Werkstatt-ID aus `stations.json`.

Durch den Überstand reicht ein Balken an jedem Rasterpunkt genau so weit wie ein querliegender: Ecken sind ohne Stufe geschlossen.

**Vorrang bei Überlappung:** Wo sich Teile treffen, zeigt die Fläche nur das Teil mit dem höchsten Vorrang, die anderen verlieren dort ihre Fläche.
Je waagerechter, desto höher (waagerecht > schräg > senkrecht); bei gleicher Neigung geht entlang x vor entlang z, und zwei aneinanderstoßende
Balken wechseln sich fest nach der Rasterposition ab. Das macht das Holz-Material `materialien/balken.gdshader` aus der Lage des Teils,
von Hand ist nichts einzustellen. Was höher ist oder übersteht, sieht man ganz normal.

## Materialien
Die Modelle enthalten nur Material-Namen. `prop.gd` setzt dafür `materialien/<name>.tres` ein:
holz, holz_alt, holz_verkohlt (für Balken/Strebe als `*_balken`/`*_strebe` mit Vorrang), eisen, stoff, seil, stein, putz, schindeln, dielen, glut, glas, asche, weide (Korbgeflecht), obst.
Die Texturen (`texturen/`, 1024², kachelbar) sind prozedural erzeugt (`blender/texturen.py`, numpy),
die UVs der Modelle sind schon in Metern gerechnet. Ein Material im Inspector ändern = alle Props ändern sich mit.
Neu anlegen: `Godot --headless --path godot -s res://assets/props/test/materialien_erzeugen.gd`.

## Modelle neu erzeugen (optional)
Python 3.13 mit `pip install bpy==5.2.2` (oder in Blender 5.2):
```
python blender/texturen.py                         # Texturen
python blender/props.py   [-- <ziel> --nur kiste,fass --vorschau <ordner>]
python blender/baukasten.py [-- <ziel> --nur wand --vorschau <ordner>]
python blender/behaelter.py [-- <ziel> --nur grubenlore --vorschau <ordner>]
python blender/deko.py    [-- <ziel> --nur amboss,brunnen --vorschau <ordner>]
python blender/taverne.py [-- <ziel> --nur bett,regal --vorschau <ordner>]
python blender/friedhof.py [-- <ziel> --nur gruft --vorschau <ordner>]
python blender/kueche.py [-- <ziel> --nur brotlaib --vorschau <ordner>]
python blender/werkstaetten.py [-- <ziel> --nur webstuhl --vorschau <ordner>]
python blender/dorf.py [-- <ziel> --nur pranger --vorschau <ordner>]
python blender/militaer.py [-- <ziel> --nur banner_rot --vorschau <ordner>]
python blender/mine_strand.py [-- <ziel> --nur steg --vorschau <ordner>]
python blender/burg_kirche.py [-- <ziel> --nur thron --vorschau <ordner>]
```
Ohne Ziel landen die Modelle in `modelle/`. `--vorschau` rendert jedes Modell mit Cycles als JPG.

## Gebäude-Baukasten (Browser) und Gebäude in Godot
`baukasten_editor/gebaeude_baukasten.html` per Doppelklick im Browser öffnen (läuft ohne Internet, alles eingebettet).
Kamera: **W/A/S/D** bewegen, **Q/E** Ansicht drehen, Mausrad fliegt in Blickrichtung (auch durch Wände und in den Keller, Drehpunkt wandert mit), Kamera bis 180° neigbar (auch von unten), **Strg+Mausrad** Ebene (auch unter 0 für Keller). Teile links wählen (Gruppen per Klick auf den Titel einklappbar, Umschalt+Klick lässt nur diese Gruppe offen), ins Raster klicken, **F** drehen, **T** hochkant, **G** kippen, **K** kaputt, **Alt+Klick** Teil übernehmen,
Werkzeuge Bearbeiten (Pfeile verschieben, Strg+Mausrad hoch/runter, Strg+D verdoppeln) und Löschen, **Z/Y** rückgängig/wiederholen. Speichern im Browser, **Exportieren** gibt die JSON-Datei.
Dieselbe Seite liegt auch als claude.ai-Artifact; dort gespeicherte Gebäude kann Claude direkt ins Repository übernehmen.

Gebäude liegen in `godot/data/gebaeude/*.json` (Format `rpg_gebaeude`, Version 1: `teile` mit `modell`, `kaputt`, `pos`, `dreh` in Godot-Koordinaten,
Grad, Reihenfolge YXZ). In Godot: Node3D mit `gebaeude.gd` (Gebaeude), Feld `datei`; `alles_kaputt` zeigt die Ruine.
Ansehen: `test/gebaeude_test.tscn` (F6, `-- --datei res://data/gebaeude/x.json [--kaputt] [--screenshot]`).
Der Editor wird mit `python baukasten_editor/bauen.py` neu gebaut (nach neuen Modellen, Texturen oder Vorlagen; bettet three.js aus `lib/` ein, MIT-Lizenz).
