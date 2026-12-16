"""Wandelt die Bergsport-Notizen aus dem Vault in Resources/inhalt.json um.

Aufruf:  python Scripts/inhalt.py [Vault-Ordner Bergsport]

Liest die Notizen, macht aus jedem YouTube-Link mit Zeitmarke einen Clip-Verweis
(clip://<videoId>-<sekunden>) und schreibt Abschnitte, Blöcke, Checklisten und
Lernkarten. Die Clips selbst liegen nie im Repo, nur ihre Kennung.
"""
import hashlib
import json
import re
import sys
from pathlib import Path

STANDARD = Path.home() / "OneDrive" / "Vault OneDrive" / "04 Ressourcen" / "Bergsport"

NOTIZEN = [
    ("knoten", "Knoten Hochtouren", "Knoten"),
    ("anker", "Ankerpunkte bauen", "Fixpunkte"),
    ("fixseil", "Fixseilraupe", "Fixseilraupe"),
    ("technik", "Hochtouren Techniken", "Techniken"),
    ("ausruestung", "Hochtouren Ausrüstung", "Ausrüstung"),
    ("erstehilfe", "Erste-Hilfe-Set Berg", "Erste Hilfe"),
]
KARTEN = "Lernkarten Hochtouren"

YT = re.compile(r"\[([^\]]+)\]\(https://www\.youtube\.com/watch\?v=([A-Za-z0-9_-]{11})&t=(\d+)s\)")
WIKI = re.compile(r"\[\[([^\]|]+)(?:\|([^\]]+))?\]\]")
LINK = re.compile(r"\[([^\]]+)\]\((https?://[^)]+)\)")

# Persönliche Bezüge aus den Notizen neutral formulieren (das Repo ist öffentlich)
ERSETZEN = [
    ("So wie Sie es gelernt haben.", "Kursvariante."),
    ("Die Variante mit zwei Mastwürfen entspricht dem, was Julian im Kurs gelernt hat.",
     "Die Variante mit zwei Mastwürfen ist die Kursvariante."),
]


def clip_id(video, sek):
    return f"{video}-{int(sek)}"


class Sammler:
    def __init__(self):
        self.clips = {}  # id -> {video, start}
        self.notiz_titel = {}  # Notizname -> id

    def inline(self, text):
        """Markdown-Zeile in App-Markdown: Clips als clip://, Wikilinks als notiz://."""
        def yt(m):
            cid = clip_id(m.group(2), m.group(3))
            self.clips[cid] = {"video": m.group(2), "start": int(m.group(3))}
            return f"[{m.group(1)}](seil://clip/{cid})"
        text = YT.sub(yt, text)

        def wiki(m):
            ziel, label = m.group(1).strip(), (m.group(2) or m.group(1)).strip()
            nid = self.notiz_titel.get(ziel)
            return f"[{label}](seil://notiz/{nid})" if nid else label
        text = WIKI.sub(wiki, text)
        return text.strip()

    def clips_in(self, text):
        return re.findall(r"seil://clip/([A-Za-z0-9_-]{11}-\d+)", text)


def stabile_id(*teile):
    return hashlib.sha1("|".join(teile).encode("utf-8")).hexdigest()[:10]


def bloecke_lesen(zeilen, s, nid, abschnitt):
    """Zeilen eines Abschnitts in Blöcke: absatz, liste, nummern, tabelle, check."""
    bloecke = []
    i = 0
    while i < len(zeilen):
        z = zeilen[i].rstrip()
        if not z.strip():
            i += 1
            continue
        if z.lstrip().startswith("|"):
            tab = []
            while i < len(zeilen) and zeilen[i].lstrip().startswith("|"):
                tab.append(zeilen[i].strip())
                i += 1
            zellen = [[s.inline(c) for c in t.strip("|").split("|")] for t in tab]
            zellen = [r for r in zellen if not all(re.fullmatch(r"-+", c.strip()) for c in r)]
            bloecke.append({"typ": "tabelle", "kopf": zellen[0], "zeilen": zellen[1:]})
            continue
        m_check = re.match(r"^(\s*)- \[[ xX]\] (.*)$", z)
        m_list = re.match(r"^(\s*)- (.*)$", z)
        m_num = re.match(r"^(\s*)(\d+)\. (.*)$", z)
        if m_check or m_list or m_num:
            typ = "check" if m_check else ("nummern" if m_num else "liste")
            punkte = []
            while i < len(zeilen):
                z2 = zeilen[i].rstrip()
                c2 = re.match(r"^(\s*)- \[[ xX]\] (.*)$", z2)
                l2 = re.match(r"^(\s*)- (.*)$", z2)
                n2 = re.match(r"^(\s*)(\d+)\. (.*)$", z2)
                if typ == "check" and c2:
                    ebene, txt = len(c2.group(1)) // 2, c2.group(2)
                elif typ == "liste" and l2 and not c2:
                    ebene, txt = len(l2.group(1)) // 2, l2.group(2)
                elif typ == "nummern" and n2:
                    ebene, txt = len(n2.group(1)) // 2, n2.group(3)
                elif typ == "nummern" and l2 and len(l2.group(1)) == 0:
                    # "- " direkt nach Nummernliste gehört dazu (Zusatz)
                    ebene, txt = 1, l2.group(2)
                elif typ == "check" and l2 and len(l2.group(1)) >= 2:
                    ebene, txt = len(l2.group(1)) // 2, l2.group(2)
                else:
                    break
                p = {"text": s.inline(txt), "ebene": ebene}
                if typ == "check" and (c2 or ebene == 0):
                    p["id"] = f"{nid}.{stabile_id(abschnitt, txt)}"
                punkte.append(p)
                i += 1
            bloecke.append({"typ": typ, "punkte": punkte})
            continue
        # Absatz: bis Leerzeile oder Strukturwechsel
        teile = []
        while i < len(zeilen) and zeilen[i].strip() and not re.match(r"^\s*(- |\d+\. |\|)", zeilen[i]):
            teile.append(zeilen[i].strip())
            i += 1
        bloecke.append({"typ": "absatz", "text": s.inline(" ".join(teile))})
    return bloecke


def notiz_lesen(pfad, nid, kurz, s):
    roh = pfad.read_text(encoding="utf-8")
    for alt, neu in ERSETZEN:
        roh = roh.replace(alt, neu)
    roh = re.sub(r"^---\n.*?\n---\n", "", roh, flags=re.S)
    zeilen = roh.splitlines()
    titel = next(z[2:].strip() for z in zeilen if z.startswith("# "))
    start = next(i for i, z in enumerate(zeilen) if z.startswith("# ")) + 1

    intro, abschnitte = [], []
    aktuell_h2, aktuell, puffer = None, None, []

    def abschliessen():
        nonlocal puffer
        if aktuell is not None:
            aktuell["bloecke"] = bloecke_lesen(puffer, s, nid, aktuell["titel"])
            aktuell["clips"] = list(dict.fromkeys(s.clips_in(json.dumps(aktuell["bloecke"]))))
        elif puffer:
            intro.extend(bloecke_lesen(puffer, s, nid, "intro"))
        puffer = []

    for z in zeilen[start:]:
        if z.startswith("## "):
            abschliessen()
            aktuell_h2 = {"id": f"{nid}.{stabile_id(z)}", "titel": z[3:].strip(), "unter": []}
            aktuell = {"id": aktuell_h2["id"] + ".0", "titel": aktuell_h2["titel"], "ebene": 2}
            aktuell_h2["eigen"] = aktuell
            abschnitte.append(aktuell_h2)
        elif z.startswith("### "):
            abschliessen()
            aktuell = {"id": f"{nid}.{stabile_id(aktuell_h2['titel'], z)}", "titel": z[4:].strip(), "ebene": 3}
            aktuell_h2["unter"].append(aktuell)
        else:
            puffer.append(z)
    abschliessen()

    gruppen = []
    for h2 in abschnitte:
        eigen = h2["eigen"]
        gruppen.append({
            "id": h2["id"],
            "titel": h2["titel"],
            "abschnitte": ([eigen] if eigen["bloecke"] else []) + h2["unter"],
            "hatUnter": bool(h2["unter"]),
        })
    return {"id": nid, "titel": titel, "kurz": kurz, "intro": intro, "gruppen": gruppen}


def karten_lesen(pfad, s):
    """Lernkarten: '## Thema', dann je Karte 'F: Frage' und 'A: Antwort' (optional 'Clip: ...')."""
    if not pfad.exists():
        return []
    karten, thema = [], ""
    frage = None
    for z in pfad.read_text(encoding="utf-8").splitlines():
        if z.startswith("## "):
            thema = z[3:].strip()
        elif z.startswith("F: "):
            frage = z[3:].strip()
        elif z.startswith("A: ") and frage:
            antwort = s.inline(z[3:].strip())
            karten.append({
                "id": "k." + stabile_id(frage),
                "thema": thema,
                "frage": s.inline(frage),
                "antwort": antwort,
                "clips": s.clips_in(antwort),
            })
            frage = None
    return karten


def texte_aus(bloecke):
    for b in bloecke:
        if b.get("text"):
            yield b["text"]
        for p in b.get("punkte", []):
            yield p["text"]
        for z in b.get("zeilen", []):
            yield from z


def clip_titel(text, m):
    """Sprechender Titel: Linktext ohne Zeitmarke, sonst das Stichwort davor."""
    link = re.sub(r"\s*(ab\s+)?\d+:\d\d$", "", m.group(1)).strip()
    link = re.sub(r"^(Video|Hochtouren|Alpinklettern|ORTOVOX|Knoten)?\s*#?\d+$", "", link).strip()
    vorher = re.sub(r"\[([^\]]+)\]\([^)]+\)", "", text[:m.start()]).replace("**", "")
    vorher = vorher.strip(" ,;.(")
    kopf = re.match(r"^([^:.]{2,40}):\s", text.replace("**", ""))
    if link and link.lower() not in ("knüpfen", "und", "sowie"):
        return link[0].upper() + link[1:]
    if kopf and len(kopf.group(1).split()) <= 4 and kopf.group(1) not in ("Wann", "Variante"):
        stich = kopf.group(1)
    else:
        teile = re.split(r"(?:,\s|\.\s|:\s|\bund\b\s)", vorher)
        stich = teile[-1].strip() if teile else vorher
    stich = re.sub(r"\s+", " ", stich).strip(" ,;.(")
    if len(stich) > 60:
        stich = stich[:57].rsplit(" ", 1)[0] + " …"
    if link.lower() == "knüpfen":
        return "Knüpfen"
    stich = stich.rstrip(":")
    if stich.count(")") > stich.count("("):
        stich = stich.rstrip(")")
    if stich.lower() in ("", "und", "sowie", "oder") or len(stich) < 4:
        return ""
    return stich[0].upper() + stich[1:]


def main():
    ordner = Path(sys.argv[1]) if len(sys.argv) > 1 else STANDARD
    ziel = Path(__file__).resolve().parent.parent / "Resources" / "inhalt.json"
    s = Sammler()
    s.notiz_titel = {datei: nid for nid, datei, _ in NOTIZEN}
    notizen = [notiz_lesen(ordner / f"{datei}.md", nid, kurz, s) for nid, datei, kurz in NOTIZEN]
    karten = karten_lesen(ordner / f"{KARTEN}.md", s)
    # Beschriftung je Clip: erste Fundstelle, sprechender Titel aus Linktext oder Satz davor
    beschriftung = {}
    for n in notizen:
        for g in n["gruppen"]:
            for a in g["abschnitte"]:
                for text in texte_aus(a["bloecke"]):
                    for m in re.finditer(r"\[([^\]]+)\]\(seil://clip/([A-Za-z0-9_-]{11}-\d+)\)", text):
                        cid = m.group(2)
                        if cid in beschriftung:
                            continue
                        beschriftung[cid] = {"abschnitt": re.sub(r"^\d+\. ", "", a["titel"]),
                                             "text": clip_titel(text, m), "notiz": n["id"], "ort": a["id"]}
    for k in karten:
        for cid in k["clips"]:
            beschriftung.setdefault(cid, {"abschnitt": k["thema"], "text": k["frage"], "notiz": "", "ort": ""})
    medien = Path.home() / "Projekte" / "Seilschaft-Medien" / "roh"
    videos = {}
    for vid in sorted({c["video"] for c in s.clips.values()}):
        info = medien / f"{vid}.info.json"
        if info.exists():
            j = json.loads(info.read_text(encoding="utf-8"))
            videos[vid] = {"titel": j.get("title", ""), "kanal": j.get("uploader", ""), "dauer": j.get("duration", 0)}
    daten = {
        "version": 1,
        "videos": videos,
        "notizen": notizen,
        "karten": karten,
        "clips": [{"id": k, **v, **beschriftung.get(k, {})} for k, v in sorted(s.clips.items())],
    }
    ziel.parent.mkdir(parents=True, exist_ok=True)
    ziel.write_text(json.dumps(daten, ensure_ascii=False, indent=1), encoding="utf-8")
    n_abschn = sum(len(g["abschnitte"]) for n in notizen for g in n["gruppen"])
    n_check = sum(len(b["punkte"]) for n in notizen for g in n["gruppen"] for a in g["abschnitte"]
                  for b in a["bloecke"] if b["typ"] == "check")
    print(f"{len(notizen)} Notizen, {n_abschn} Abschnitte, {n_check} Checklistenpunkte, "
          f"{len(karten)} Lernkarten, {len(s.clips)} Clips -> {ziel}")


if __name__ == "__main__":
    main()
