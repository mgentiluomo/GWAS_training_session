"""Stage one practice dataset for packaging (author side only; students never run this).

    python -I scripts/author/stage_practice.py --letter a --data C:/WEB_site/data_sources/practice2026/practice_a

Copies the student files written by make_sim2026.py --scenario practice_<letter> into a NEW folder
practice-stage-<letter>-2026.1 under the author work folder, leaving out the checkpoints made by
verify_sim2026.py (the practice has no restart points) and PLINK logs. Writes SHA256SUMS.txt beside the
copy, together with the self-check key practice_key.tsv written by the reference run of the practice
notebook (PRACTICE_WRITE_KEY=1). scripts/package_release.py --package practice-<letter> then builds the encrypted ZIP from it.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
WORK = Path(os.environ.get("COURSE_RELEASE_WORK") or r"C:\WEB_site\data_sources\codex_work")
KEEP = ("array", "final_report", "grch37_exercise", "lab_export", "pca_reference", "phenotypes")
# The official UCSC lift-over chain of step 2.6, as in the course release (not written by the generator)
CHAIN = WORK / "classroom-stage-2026.1-final" / "grch37_exercise" / "hg19ToHg38.over.chain.gz"


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def stage(data: Path, letter: str, key_file: Path, work: Path = WORK, release: str = "2026.1", chain: Path = CHAIN) -> dict:
    key = json.loads((data / "instructor" / "answer_key.json").read_text(encoding="utf-8"))
    scenario = key["dataset"].get("scenario")
    if scenario != f"practice_{letter}":
        raise SystemExit(f"{data} holds scenario {scenario!r}, not practice_{letter}")
    target = work / f"practice-stage-{letter}-{release}"
    if target.exists():
        raise SystemExit(f"{target} exists already: choose a new release name or move it away")
    student = data / "student"
    files = [p for p in sorted(student.rglob("*")) if p.is_file() and p.suffix.lower() != ".log"
             and (p.relative_to(student).parts[0] in KEEP or p.relative_to(student).as_posix() == "README_simulated.txt")]
    for p in files:
        out = target / p.relative_to(student)
        out.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(p, out)
    head = key_file.read_text(encoding="utf-8").splitlines()[0].split("\t")
    if head != ["profile", "step", "item", "sha256"]:
        raise SystemExit(f"{key_file} is not a practice self-check key")
    shutil.copy2(key_file, target / "practice_key.tsv")
    if not (student / "grch37_exercise" / "legacy_grch37.bed").exists():
        raise SystemExit(f"{student} has no GRCh37 exercise: build it again with the current generator")
    shutil.copy2(chain, target / "grch37_exercise" / chain.name)
    sums = [(sha256(target / p.relative_to(student)), p.relative_to(student).as_posix()) for p in files]
    sums.append((sha256(target / "practice_key.tsv"), "practice_key.tsv"))
    sums.append((sha256(target / "grch37_exercise" / chain.name), f"grch37_exercise/{chain.name}"))
    (work / f"{target.name}.SHA256SUMS.txt").write_text("".join(f"{h}  {n}\n" for h, n in sums), encoding="ascii")
    return {"staged": str(target), "files": len(files) + 2, "bytes": sum(p.stat().st_size for p in files)}


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    p.add_argument("--letter", choices=("a", "b", "c"), required=True)
    p.add_argument("--data", type=Path, required=True, help="the folder written by make_sim2026.py")
    p.add_argument("--key", type=Path, required=True,
                   help="practice_key.tsv from the reference run of practice/solution/test_yourself_solution.qmd")
    a = p.parse_args()
    if REPO in a.data.resolve().parents:
        sys.exit("--data must be outside the repository")
    print(json.dumps(stage(a.data.resolve(), a.letter, a.key.resolve()), indent=1))


if __name__ == "__main__":
    main()
