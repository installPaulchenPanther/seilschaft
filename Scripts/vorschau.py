"""Baut eine HTML-Vorschau der App-Bildschirme aus Resources/inhalt.json und den Design-Tokens.

Aufruf: python Scripts/vorschau.py <Medienordner>
Schreibt <Medienordner>/vorschau/index.html (außerhalb des Repos, weil Vorschaubilder der Clips
fremdes Material sind). Nur zum Ansehen vor dem Bauen, kein Teil der App.
"""
import html
import json
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
medien = Path(sys.argv[1])
aus = medien / "vorschau"
aus.mkdir(parents=True, exist_ok=True)
inhalt = json.loads((REPO / "Resources" / "inhalt.json").read_text(encoding="utf-8"))
tok = json.loads((REPO / "replica" / "design" / "tokens.json").read_text(encoding="utf-8"))["color"]

ICON = {
    "play": '<svg viewBox="0 0 24 24" width="1em" height="1em"><circle cx="12" cy="12" r="11" fill="currentColor"/><path d="M10 8l6 4-6 4z" fill="var(--surface)"/></svg>',
    "chev": '<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="2.5"><path d="M9 6l6 6-6 6"/></svg>',
    "check": '<svg viewBox="0 0 24 24" width="28" height="28"><circle cx="12" cy="12" r="11" fill="var(--success)"/><path d="M7 12.5l3.2 3.2L17 9" stroke="#fff" stroke-width="2.4" fill="none" stroke-linecap="round"/></svg>',
    "circle": '<svg viewBox="0 0 24 24" width="28" height="28"><circle cx="12" cy="12" r="10.5" fill="none" stroke="var(--border-input)" stroke-width="1.6"/></svg>',
    "knoten": '<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M4 18c4 0 4-12 8-12s4 12 8 12"/><circle cx="12" cy="12" r="3"/></svg>',
    "berg": '<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M2 19l7-12 4 6 3-4 6 10z"/></svg>',
    "liste": '<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M9 6h11M9 12h11M9 18h11M4 6l1 1 2-2M4 12l1 1 2-2M4 18l1 1 2-2"/></svg>',
    "karten": '<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="3" y="7" width="14" height="13" rx="2"/><path d="M7 4h12a2 2 0 012 2v11"/></svg>',
    "film": '<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="3" y="5" width="18" height="14" rx="2"/><path d="M10 9l5 3-5 3z" fill="currentColor"/></svg>',
    "lupe": '<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2"><circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/></svg>',
    "zurueck": '<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2.4"><path d="M15 5l-7 7 7 7"/></svg>',
}


def md(s):
    s = html.escape(s, quote=False)
    s = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", s)
    s = re.sub(r"\[([^\]]+)\]\(seil://clip/[^)]+\)", lambda m: f'<a class="clip">{ICON["play"]}&nbsp;{m.group(1)}</a>', s)
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r'<a class="link">\1</a>', s)
    return s


def bloecke(bl):
    out = []
    for b in bl:
        if b["typ"] == "absatz":
            out.append(f'<p>{md(b["text"])}</p>')
        elif b["typ"] in ("liste", "nummern"):
            n = 0
            items = []
            for p in b["punkte"]:
                if b["typ"] == "nummern" and p["ebene"] == 0:
                    n += 1
                    marke = f'<span class="num">{n}.</span>'
                else:
                    marke = '<span class="dot"></span>'
                items.append(f'<div class="li" style="margin-left:{p["ebene"]*24}px">{marke}<div>{md(p["text"])}</div></div>')
            out.append('<div class="liste">' + "".join(items) + "</div>")
        elif b["typ"] == "check":
            for i, p in enumerate(b["punkte"]):
                if p.get("id"):
                    an = i % 3 != 2
                    out.append(f'<div class="check {"an" if an else ""}">{ICON["check"] if an else ICON["circle"]}<div>{md(p["text"])}</div></div>')
                else:
                    out.append(f'<div class="sub">{md(p["text"])}</div>')
        elif b["typ"] == "tabelle":
            rows = "".join(f'<div class="tr"><b>{md(z[0])}</b><div class="acc">{md(z[1])}</div></div>' for z in b["zeilen"])
            out.append(f'<div class="flaeche tab">{rows}</div>')
    return "".join(out)


def thumb(cid):
    p = medien / "clips" / f"{cid}.jpg"
    return f'../clips/{cid}.jpg' if p.exists() else ""


def kachel(c):
    t = thumb(c["id"])
    bild = f'<img src="{t}">' if t else '<div class="leer"></div>'
    zm = f'{c["start"] // 60}:{c["start"] % 60:02d}'
    return f'<div class="kachel"><div class="bild">{bild}<span class="zm">{ICON["play"]} {zm}</span></div><div class="kt">{html.escape(c.get("text") or c.get("abschnitt",""))}</div></div>'


def tabbar(aktiv):
    tabs = [("Knoten", "knoten"), ("Technik", "berg"), ("Listen", "liste"), ("Lernen", "karten"), ("Clips", "film")]
    return '<nav class="tabbar">' + "".join(
        f'<div class="tab {"on" if t == aktiv else ""}">{ICON[i]}<span>{t}</span></div>' for t, i in tabs) + "</nav>"


def phone(titel, body, tab, gross=True, zurueck=None):
    kopf = (f'<div class="nav">{ICON["zurueck"]}<span>{zurueck}</span></div>' if zurueck else "")
    t = f'<h1 class="gross">{titel}</h1>' if gross else ""
    return f'''<figure><div class="phone"><div class="status"><b>9:41</b><span>Offline</span></div>{kopf}<div class="scroll">{t}{body}</div>{tabbar(tab)}</div><figcaption></figcaption></figure>'''


N = {n["id"]: n for n in inhalt["notizen"]}
C = {c["id"]: c for c in inhalt["clips"]}

# 1 Knoten-Tab
kn = N["knoten"]
zeilen = []
for g in kn["gruppen"]:
    if g["hatUnter"]:
        rows = "".join(f'<div class="row"><span>{a["titel"]}</span><span class="badge">{ICON["play"]} {len(a["clips"])}</span>{ICON["chev"]}</div>' for a in g["abschnitte"][:9])
        zeilen.append(f'<div class="ueb">{g["titel"]}</div><div class="gruppe">{rows}</div>')
einzeln = "".join(f'<div class="row"><span>{g["titel"]}</span>{ICON["chev"]}</div>' for g in kn["gruppen"] if not g["hatUnter"])
s1 = phone("Knoten", f'<div class="suche">{ICON["lupe"]} Knoten, Technik, Zahl …</div><div class="ueb">Mehr</div><div class="gruppe">{einzeln}</div>' + "".join(zeilen), "Knoten")

# 2 Abschnitt Sackstich
a = kn["gruppen"][1]["abschnitte"][0]
leiste = '<div class="leiste">' + "".join(kachel(C[c]) for c in a["clips"]) + "</div>"
s2 = phone("", f'<h2>{a["titel"]}</h2>{leiste}{bloecke(a["bloecke"])}', "Knoten", False, "Knoten")

# 3 Technik: Fixseilraupe Kursvariante
fx = next(g for g in N["fixseil"]["gruppen"] if g["titel"].startswith("Variante B"))["abschnitte"][0]
leiste = '<div class="leiste">' + "".join(kachel(C[c]) for c in fx["clips"]) + "</div>"
s3 = phone("", f'<h2>{fx["titel"]}</h2>{leiste}{bloecke(fx["bloecke"])}', "Technik", False, "Technik")

# 4 Listen: Ausrüstung
au = N["ausruestung"]["gruppen"][1]["abschnitte"][0]
punkte = [p for b in au["bloecke"] if b["typ"] == "check" for p in b["punkte"] if p.get("id")]
fertig = sum(1 for i, p in enumerate(punkte) if i % 3 != 2)
s4 = phone("", f'<h2>{au["titel"]}</h2><div class="fort"><b>{fertig} von {len(punkte)}</b> eingepackt<div class="bar"><i style="width:{fertig/len(punkte)*100:.0f}%"></i></div></div>{bloecke(au["bloecke"])}', "Listen", False, "Listen")

# 5 Lernkarte, Antwort aufgedeckt
k = next(k for k in inhalt["karten"] if k["frage"].startswith("Seilabstand"))
s5 = phone("", f'''<div class="runde"><span>Karte 4 von 15</span><div class="bar"><i style="width:27%"></i></div></div>
<div class="karte"><div class="thema">{k["thema"]}</div><div class="frage">{md(k["frage"])}</div><hr><div class="antwort">{md(k["antwort"])}</div></div>
<div class="bew"><button class="b1"><b>Nochmal</b><span>1 Min</span></button><button><b>Schwer</b><span>1 Tag</span></button><button class="b3"><b>Gut</b><span>3 Tage</span></button><button><b>Leicht</b><span>4 Tage</span></button></div>''', "Lernen", False, "Lernen")

# 6 Lernen Start
themen = {}
for kk in inhalt["karten"]:
    themen[kk["thema"]] = themen.get(kk["thema"], 0) + 1
trows = "".join(f'<div class="row"><span>{t}</span><span class="muted">{n} Karten</span></div>' for t, n in themen.items())
s6 = phone("Lernen", f'''<div class="flaeche stat"><div><b class="zahl">15</b><span>heute dran</span></div><div><b class="zahl">0</b><span>sitzen</span></div><div><b class="zahl">{len(inhalt["karten"])}</b><span>Karten</span></div></div>
<button class="prim">Lernen starten (15 Karten)</button><div class="ueb">Themen</div><div class="gruppe">{trows}</div>''', "Lernen")

# 7 Clips
vids = []
for vid in list(dict.fromkeys(c["video"] for c in inhalt["clips"]))[:2]:
    v = inhalt["videos"].get(vid, {})
    rows = "".join(f'<div class="crow"><div class="mini">{"<img src=" + chr(34) + thumb(c["id"]) + chr(34) + ">" if thumb(c["id"]) else ""}</div><div><b>{html.escape(c.get("text") or c.get("abschnitt",""))}</b><span class="muted">{c.get("abschnitt","")}, ab {c["start"]//60}:{c["start"]%60:02d}</span></div></div>' for c in inhalt["clips"] if c["video"] == vid)
    vids.append(f'<div class="ueb">{v.get("kanal","")}: {v.get("titel", vid)}</div><div class="gruppe">{rows}</div>')
s7 = phone("Clips", f'''<div class="flaeche"><div><b class="zahl">{len(inhalt["clips"])}</b> <span class="muted">von {len(inhalt["clips"])} Clips offline</span></div><div class="bar g"><i style="width:100%"></i></div>
<button class="prim">Clip-Paket erneut importieren</button><p class="klein">Paket "Seilschaft Clips.tar" in OneDrive, Ordner "Seilschaft App". Es bleibt privat und liegt nie im Repo.</p></div>''' + "".join(vids), "Clips")

css = f"""
:root {{ --bg:{tok['bg']}; --surface:{tok['surface']}; --dim:{tok['surface-dim']}; --border:{tok['border']}; --border-stark:{tok['border-stark']};
--text:{tok['text']}; --muted:{tok['text-muted']}; --accent:{tok['accent']}; --on-accent:{tok['on-accent']};
--accent-soft:{tok['accent-soft']}; --success:{tok['success']}; --surface-glas:rgba(23,24,28,.72); }}
* {{ box-sizing:border-box; }}
body {{ margin:0; background:#2b2c31; font-family:-apple-system,"SF Pro Text","Segoe UI",system-ui,sans-serif; color:var(--text); }}
.wand {{ display:flex; flex-wrap:wrap; gap:28px; padding:28px; }}
figure {{ margin:0; }}
.phone {{ width:390px; height:844px; background:var(--bg); border-radius:46px; overflow:hidden; position:relative;
  box-shadow:0 0 0 10px #000, 0 0 0 11px #3a3a3e, 0 18px 40px rgba(0,0,0,.45); display:flex; flex-direction:column; }}
.status {{ display:flex; justify-content:space-between; padding:16px 30px 6px; font-size:15px; }}
.status span {{ color:var(--muted); font-size:13px; }}
.nav {{ display:flex; align-items:center; gap:2px; color:var(--accent); font-size:17px; padding:6px 10px; }}
.scroll {{ flex:1; overflow:hidden; padding:0 16px 90px; }}
h1.gross {{ font-size:34px; margin:8px 4px 14px; letter-spacing:-.02em; font-weight:800; }}
h2 {{ font-size:24px; margin:6px 4px 16px; letter-spacing:-.015em; font-weight:800; line-height:1.2; }}
p, .li, .check, .sub {{ font-size:17px; line-height:1.45; }}
p {{ margin:0 0 14px; }}
b {{ font-weight:650; }}
a.clip, a.link {{ color:var(--accent); font-weight:600; text-decoration:none; white-space:normal; }}
a.clip svg {{ vertical-align:-2px; }}
.suche {{ background:var(--dim); border:1px solid var(--border); border-radius:12px; padding:10px 12px; color:var(--muted); display:flex; gap:8px; align-items:center; margin-bottom:12px; font-size:17px; }}
.ueb {{ font-size:12px; font-weight:600; letter-spacing:.08em; text-transform:uppercase; color:var(--muted); margin:20px 6px 8px; }}
.gruppe {{ background:var(--surface-glas); border:1px solid var(--border); border-radius:24px; overflow:hidden; box-shadow:0 10px 20px rgba(0,0,0,.45); }}
.row {{ display:flex; align-items:center; gap:10px; min-height:52px; padding:0 16px; border-bottom:1px solid var(--border); font-size:17px; font-weight:600; }}
.row:last-child {{ border-bottom:0; }}
.row span:first-child {{ flex:1; }}
.row > svg {{ color:#5c5d63; }}
.badge {{ color:var(--accent); font-size:14px; display:flex; gap:4px; align-items:center; font-weight:600; }}
.badge svg {{ color:var(--accent); }} .badge svg path {{ fill:var(--bg); }}
.muted {{ color:var(--muted); font-weight:400; font-size:15px; display:block; }}
.leiste {{ display:flex; gap:12px; overflow:hidden; margin:0 -16px 18px; padding:0 16px; }}
.kachel {{ width:210px; flex:none; }}
.bild {{ width:210px; height:118px; border-radius:16px; overflow:hidden; position:relative; background:var(--dim); border:1px solid var(--border); }}
.bild img {{ width:100%; height:100%; object-fit:cover; }}
.zm {{ position:absolute; left:8px; bottom:8px; background:rgba(11,11,13,.72); color:#fff; border-radius:99px; padding:4px 9px; font-size:13px; font-weight:600; display:flex; gap:4px; align-items:center; }}
.zm svg {{ color:var(--accent); }} .zm svg path {{ fill:var(--bg); }}
.kt {{ font-size:15px; font-weight:600; margin:8px 2px 0; line-height:1.3; }}
.liste {{ margin-bottom:14px; }}
.li {{ display:flex; gap:10px; margin-bottom:10px; }}
.dot {{ width:5px; height:5px; background:var(--muted); border-radius:50%; flex:none; margin:11px 8px 0 9px; }}
.num {{ color:var(--accent); font-weight:700; min-width:22px; text-align:right; }}
a.clip svg path {{ fill:var(--bg); }}
.check {{ display:flex; gap:12px; align-items:flex-start; min-height:56px; padding:12px 0 6px; }}
.check svg {{ flex:none; margin-top:-3px; }} .check svg circle[stroke] {{ stroke:var(--muted); }}
.check.an svg circle {{ fill:var(--success); }} .check.an svg path {{ stroke:var(--bg); }}
.check.an > div {{ color:var(--muted); }}
.sub {{ color:var(--muted); padding-left:42px; margin-bottom:6px; }}
.flaeche {{ background:var(--surface-glas); border:1px solid var(--border); border-radius:24px; padding:18px; margin-bottom:12px; box-shadow:0 10px 20px rgba(0,0,0,.45); }}
.tab .tr {{ padding:10px 0; border-bottom:1px solid var(--border); }}
.acc {{ color:var(--accent); }}
.fort {{ margin:0 4px 10px; font-size:15px; color:var(--muted); }}
.fort b {{ color:var(--text); font-size:17px; }}
.bar {{ height:6px; background:var(--dim); border-radius:4px; margin-top:8px; overflow:hidden; }}
.bar i {{ display:block; height:100%; background:var(--accent); border-radius:4px; }}
.bar.g i {{ background:var(--success); }}
.runde {{ font-size:15px; color:var(--muted); margin:6px 4px 16px; }}
.karte {{ background:var(--surface-glas); border:1px solid var(--border-stark); border-radius:24px; padding:24px; min-height:420px; box-shadow:0 20px 40px rgba(0,0,0,.5); }}
.thema {{ font-size:12px; font-weight:600; letter-spacing:.08em; text-transform:uppercase; color:var(--accent); }}
.frage {{ font-size:27px; font-weight:800; line-height:1.22; margin:12px 0; letter-spacing:-.015em; }}
.karte hr {{ border:0; border-top:1px solid var(--border); margin:18px 0; }}
.antwort {{ font-size:19px; line-height:1.45; }}
.bew {{ display:grid; grid-template-columns:repeat(4,1fr); gap:8px; margin-top:16px; }}
.bew button {{ min-height:64px; border-radius:16px; border:1px solid var(--border-stark); background:var(--surface); font:inherit; display:flex; flex-direction:column; align-items:center; justify-content:center; gap:2px; color:var(--text); }}
.bew button span {{ font-size:13px; color:var(--muted); }}
.bew .b3 {{ background:var(--accent); border-color:var(--accent); color:var(--on-accent); }} .bew .b3 span {{ color:var(--on-accent); opacity:.75; }}
button.prim {{ width:100%; min-height:54px; border:0; border-radius:99px; background:var(--accent); color:var(--on-accent); font:inherit; font-size:17px; font-weight:650; margin:14px 0 4px; }}
.stat {{ display:flex; justify-content:space-between; }}
.stat div {{ display:flex; flex-direction:column; }}
.zahl {{ font-size:40px; font-weight:800; letter-spacing:-.02em; }}
.stat span {{ color:var(--muted); font-size:13px; text-transform:uppercase; letter-spacing:.06em; font-weight:600; }}
.klein {{ font-size:13px; color:var(--muted); margin:10px 0 0; }}
.crow {{ display:flex; gap:12px; align-items:center; min-height:66px; padding:8px 14px; border-bottom:1px solid var(--border); font-size:15px; }}
.crow b {{ display:block; }}
.mini {{ width:96px; height:54px; border-radius:10px; overflow:hidden; background:var(--dim); flex:none; }}
.mini img {{ width:100%; height:100%; object-fit:cover; }}
.tabbar {{ position:absolute; bottom:0; left:0; right:0; height:84px; background:rgba(11,11,13,.92); backdrop-filter:blur(20px); border-top:1px solid var(--border); display:flex; justify-content:space-around; padding-top:8px; }}
.tab {{ display:flex; flex-direction:column; align-items:center; gap:3px; font-size:11px; color:#6e6e73; width:70px; }}
.tab.on {{ color:var(--accent); }}
"""
seiten = [s1, s2, s3, s4, s6, s5, s7]
(aus / "index.html").write_text(f'<!doctype html><html lang="de"><meta charset="utf-8"><title>Seilschaft Vorschau</title><style>{css}</style><div class="wand">{"".join(seiten)}</div></html>', encoding="utf-8")
print(aus / "index.html")
