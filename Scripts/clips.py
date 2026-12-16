"""Schneidet die Clips für Seilschaft und packt sie als privates Datenpaket.

Aufruf:  python Scripts/clips.py <Medienordner> [<Zielordner>]

Medienordner/roh enthält die mit yt-dlp geladenen Videos (<id>.mp4, <id>.*.vtt,
<id>.info.json). Die Startpunkte kommen aus Resources/inhalt.json (Links mit
Zeitmarke in den Notizen). Ende: die nächste Zeitmarke im selben Video; ist die
Lücke zu groß oder ist es die letzte Stelle, endet der Clip an einer Sprechpause
laut Untertitel. Das Paket (Seilschaft Clips.tar) kommt in den OneDrive-Ordner
"Seilschaft App" und nie ins Repo: Die Videos gehören Alpenverein und ORTOVOX.
"""
import json
import re
import subprocess
import sys
import tarfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MAX_LAENGE = 150      # Sekunden: länger wird an einer Sprechpause gekürzt
ZIEL_LAENGE = 90      # so lang soll ein gekürzter Clip ungefähr werden
MIN_LAENGE = 8


def zeit(s):
    h, m, rest = s.split(":") if s.count(":") == 2 else ("0", *s.split(":"))
    return int(h) * 3600 + int(m) * 60 + float(rest.replace(",", "."))


def cues(vtt):
    """Liste (start, ende) aller Untertitel-Einblendungen."""
    if not vtt:
        return []
    out = []
    for m in re.finditer(r"(\d[\d:.,]+) --> (\d[\d:.,]+)", vtt.read_text(encoding="utf-8", errors="ignore")):
        out.append((zeit(m.group(1)), zeit(m.group(2))))
    return sorted(set(out))


def pause_ende(cs, start, frueh, spaet):
    """Ende einer Einblendung zwischen frueh und spaet mit der längsten Pause danach."""
    beste, beste_luecke = None, -1
    for i, (a, b) in enumerate(cs):
        if not (start + frueh <= b <= start + spaet):
            continue
        naechste = next((x for x, _ in cs[i + 1:] if x > b - 0.01), b + 2)
        luecke = naechste - b
        # leicht bevorzugt nahe an ZIEL_LAENGE
        wert = luecke - abs((b - start) - ZIEL_LAENGE) / 60
        if wert > beste_luecke:
            beste, beste_luecke = b, wert
    return beste


def untertitel(roh, vid):
    for sprache in ("de", "de-orig", "en", "en-orig"):
        p = roh / f"{vid}.{sprache}.vtt"
        if p.exists():
            return p
    return None


def plan(roh, clips):
    pro_video = {}
    for c in clips:
        pro_video.setdefault(c["video"], set()).add(c["start"])
    ergebnis = []
    for vid, starts in sorted(pro_video.items()):
        info = json.loads((roh / f"{vid}.info.json").read_text(encoding="utf-8"))
        dauer = float(info["duration"])
        cs = cues(untertitel(roh, vid))
        st = sorted(starts)
        for i, s in enumerate(st):
            naechster = st[i + 1] if i + 1 < len(st) else dauer
            ende = naechster
            grund = "nächste Stelle" if i + 1 < len(st) else "Videoende"
            if ende - s > MAX_LAENGE:
                p = pause_ende(cs, s, 45, MAX_LAENGE)
                ende, grund = (p + 0.4, "Sprechpause") if p else (s + ZIEL_LAENGE, "gekürzt")
            ende = min(ende, dauer)
            if ende - s < MIN_LAENGE:
                ende = min(s + MIN_LAENGE, dauer)
            ergebnis.append({
                "id": f"{vid}-{s}", "video": vid, "start": s, "ende": round(ende, 1),
                "grund": grund, "titel": info.get("title", ""), "kanal": info.get("uploader", ""),
            })
    return ergebnis


def schneiden(roh, aus, c):
    quelle = roh / f"{c['video']}.mp4"
    mp4, jpg = aus / f"{c['id']}.mp4", aus / f"{c['id']}.jpg"
    if not mp4.exists():
        subprocess.run([
            "ffmpeg", "-v", "error", "-y", "-ss", str(c["start"]), "-to", str(c["ende"]), "-i", str(quelle),
            "-vf", "scale=-2:'min(720,ih)'", "-c:v", "hevc_nvenc", "-preset", "p6", "-rc", "vbr",
            "-cq", "30", "-b:v", "0", "-tag:v", "hvc1", "-c:a", "aac", "-b:a", "80k", "-ac", "1",
            "-movflags", "+faststart", str(mp4)], check=True)
    if not jpg.exists():
        subprocess.run([
            "ffmpeg", "-v", "error", "-y", "-ss", str(min(c["start"] + 1.5, c["ende"] - 0.5)), "-i", str(quelle),
            "-frames:v", "1", "-vf", "scale=480:-2", "-q:v", "5", str(jpg)], check=True)


def main():
    medien = Path(sys.argv[1])
    ziel = Path(sys.argv[2]) if len(sys.argv) > 2 else Path.home() / "OneDrive" / "Seilschaft App"
    roh, aus = medien / "roh", medien / "clips"
    aus.mkdir(parents=True, exist_ok=True)
    inhalt = json.loads((REPO / "Resources" / "inhalt.json").read_text(encoding="utf-8"))
    fehlend = sorted({c["video"] for c in inhalt["clips"] if not (roh / f"{c['video']}.mp4").exists()})
    if fehlend:
        print("Fehlende Videos:", ", ".join(fehlend))
    clips = [c for c in inhalt["clips"] if c["video"] not in fehlend]
    p = plan(roh, clips)
    (medien / "plan.json").write_text(json.dumps(p, ensure_ascii=False, indent=1), encoding="utf-8")
    for n, c in enumerate(p, 1):
        schneiden(roh, aus, c)
        print(f"{n}/{len(p)} {c['id']} {c['ende'] - c['start']:.0f}s ({c['grund']})", flush=True)

    manifest = {"version": 1, "clips": [
        {k: c[k] for k in ("id", "video", "start", "ende", "titel", "kanal")} for c in p]}
    (aus / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    ziel.mkdir(parents=True, exist_ok=True)
    paket = ziel / "Seilschaft Clips.tar"
    tmp = paket.with_suffix(".tar.tmp")
    with tarfile.open(tmp, "w", format=tarfile.USTAR_FORMAT) as tar:
        tar.add(aus / "manifest.json", arcname="manifest.json")
        for c in p:
            tar.add(aus / f"{c['id']}.mp4", arcname=f"{c['id']}.mp4")
            tar.add(aus / f"{c['id']}.jpg", arcname=f"{c['id']}.jpg")
    tmp.replace(paket)
    gesamt = sum(c["ende"] - c["start"] for c in p)
    print(f"{len(p)} Clips, {gesamt / 60:.0f} min, Paket {paket.stat().st_size / 1e6:.0f} MB -> {paket}")


if __name__ == "__main__":
    main()
