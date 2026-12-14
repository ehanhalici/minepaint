#!/usr/bin/env python3
"""Yapilandirilmis log satiri envanteri kapisi (Faz 11.1): kaynakta uretilebilen her `"event":..` satiri en az bir
testte uretilir.

Kaynak: src/ altindaki .dats dosyalarinda yorum disi her `\\"event\\":\\"` gecisi TAM bicimli bir dize sabiti olmalidir:
    "{\\"level\\":\\"L\\",\\"event\\":\\"E\\",\\"status\\":\\"S\\",\\"reason\\":\\"R\\",\\"fallback\\":\\"F\\"}"
(log metni ATS'te sabit dizedir; bicimlenmis/birlestirilmis satir yoktur: baska bicim kapi hatasidir). Anahtar (E, R)
kaynakta tek bir sablona karsilik gelmelidir.

Tablo: tests/log_inventory.txt, her satir `E/R  test [; test ...]` ya da `E/R  ulasilamaz: <gerekce>`. Test
`yol#etiket` bicimindedir (etiket bosluk icerebilir; testler `;` ile ayrilir): yol depo kokune goredir; etiket dosyada
gecmeli ve R (reason) etiketin ilk gecisinin 5 satir oncesi ile 60 satir sonrasi arasinda gecmelidir (senaryonun satiri gercekten denetledigi kaba ama kesin bir sinama).

Kapi hatalari: tabloda olmayan sablon, kaynakta olmayan tablo satiri, testsiz satir, cozulemeyen test referansi.
`ulasilamaz:` satirlari kabul edilir ama ayri satirda listelenir (ana oturum karari; kod silinmez).
Kullanim: python3 scripts/check_log_inventory.py [--list]
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TABLE = ROOT / "tests" / "log_inventory.txt"
WINDOW = 60
BEFORE = 5

FULL = re.compile(
    r'"\{\\"level\\":\\"(warn|error)\\",\\"event\\":\\"([a-z0-9_]+)\\",\\"status\\":\\"([a-z_]+)\\",'
    r'\\"reason\\":\\"([a-z0-9_]+)\\",\\"fallback\\":\\"([a-z0-9_]+)\\"\}"')
ANY_EVENT = re.compile(r'\\"event\\":\\"')


def source_templates(errors):
    tpl = {}
    for path in sorted((ROOT / "src").rglob("*.dats")):
        rel = path.relative_to(ROOT).as_posix()
        for no, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            code = line.split("//", 1)[0] if line.lstrip().startswith("//") else line
            if not ANY_EVENT.search(code):
                continue
            n_any = len(ANY_EVENT.findall(code))
            found = FULL.findall(code)
            if len(found) != n_any:
                errors.append(f"{rel}:{no}: tam bicimli olmayan log sabiti (kapi yalniz sabit dize sablonu tanir)")
                continue
            for level, ev, status, reason, fb in found:
                key = f"{ev}/{reason}"
                text = (f'{{"level":"{level}","event":"{ev}","status":"{status}","reason":"{reason}",'
                        f'"fallback":"{fb}"}}')
                if key in tpl and tpl[key][0] != text:
                    errors.append(f"{rel}:{no}: {key} iki farkli sablona karsilik geliyor")
                tpl.setdefault(key, (text, f"{rel}:{no}"))
    return tpl


def read_table(errors):
    rows = {}
    for no, raw in enumerate(TABLE.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 1)
        key = parts[0]
        rest = parts[1].strip() if len(parts) > 1 else ""
        if key in rows:
            errors.append(f"tests/log_inventory.txt:{no}: {key} iki kez")
        rows[key] = (no, rest)
    return rows


def check_ref(ref, reason):
    if "#" not in ref:
        return f"{ref}: `yol#etiket` bicimi degil"
    rel, label = ref.split("#", 1)
    path = ROOT / rel
    if not path.is_file():
        return f"{ref}: dosya yok"
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    for i, line in enumerate(lines):
        if label in line:
            if any(reason in w for w in lines[max(0, i - BEFORE):i + WINDOW]):
                return None
            return f"{ref}: etiketin cevresinde (-{BEFORE} .. +{WINDOW} satir) `{reason}` yok"
    return f"{ref}: etiket dosyada yok"


def main():
    errors = []
    tpl = source_templates(errors)
    rows = read_table(errors)
    unreachable = []
    for key in sorted(tpl):
        if key not in rows:
            errors.append(f"{key}: kaynakta var ({tpl[key][1]}), tests/log_inventory.txt'te yok")
    for key, (no, rest) in sorted(rows.items(), key=lambda kv: kv[1][0]):
        if key not in tpl:
            errors.append(f"tests/log_inventory.txt:{no}: {key} kaynakta yok")
            continue
        if rest.startswith("ulasilamaz:"):
            unreachable.append(f"{key}: {rest[len('ulasilamaz:'):].strip()}")
            continue
        refs = [r.strip() for r in rest.split(";") if r.strip()]
        if not refs:
            errors.append(f"tests/log_inventory.txt:{no}: {key} icin test yok")
        reason = key.split("/", 1)[1]
        for ref in refs:
            msg = check_ref(ref, reason)
            if msg:
                errors.append(f"tests/log_inventory.txt:{no}: {key}: {msg}")
    if "--list" in sys.argv:
        for key in sorted(tpl):
            print(f"{key:48s} {rows.get(key, (0, '-'))[1]}")
    for u in unreachable:
        print(f"[ulasilamaz] {u}")
    for e in errors:
        print(f"FAIL log envanteri: {e}")
    print(f"log envanteri: sablon={len(tpl)} testli={len(tpl) - len(unreachable)} ulasilamaz={len(unreachable)} "
          f"hata={len(errors)}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
