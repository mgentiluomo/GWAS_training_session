"""Build the student notebook practice/test_yourself.qmd from the solution notebook.

The solution (practice/solution/test_yourself_solution.qmd) holds the complete, tested code of every step.
The student notebook keeps the text, the start chunk and the self-check, but each step chunk becomes:

- an empty chunk with the instructions of the step (its numbered comments) and the practice_record() call
  that records the result and runs the self-check;
- a collapsed hint with the same code, where thresholds and the key PLINK options are replaced by ___.

Steps that record inside a loop keep their code in the chunk, with the same gaps, because the loop is
the frame the student completes.

Run: python -I scripts/author/make_practice_exercise.py [--check]
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOLUTION = ROOT / "practice" / "solution" / "test_yourself_solution.qmd"
STUDENT = ROOT / "practice" / "test_yourself.qmd"

KEEP_OPTIONS = {"--pfile", "--bfile", "--out", "--make-pgen", "--threads", "--memory"}
GAP = "___"

WHERE = re.compile(r"^\*\*Where this code comes from\.\*\* Course step (\S+): see the \[step page\]\(([^)]+)\) "
                   r"or the section \"Step \S+\" of `([^`]+)` in your project\..*$")


def gapped(code):
    code = re.sub(r"cfg\$thr\$\w+", GAP, code)

    def option(m):
        return m.group(0) if m.group(1) in KEEP_OPTIONS else f'"{GAP}"'
    return re.sub(r'"(--[a-z0-9-]+)"', option, code)


def record_calls(lines):
    """Top-level practice_record(...) calls, with their continuation lines."""
    out, i = [], 0
    while i < len(lines):
        if lines[i].startswith("practice_record("):
            block, depth = [], 0
            while i < len(lines):
                block.append(lines[i])
                depth += lines[i].count("(") - lines[i].count(")")
                i += 1
                if depth <= 0:
                    break
            out.extend(block)
        else:
            i += 1
    return out


def student_chunk(label, body):
    lines = body.split("\n")
    in_loop = any(l.lstrip().startswith("practice_record(") and l.startswith((" ", "\t")) for l in lines)
    if in_loop:
        chunk = ["# Complete the gaps marked ___ (thresholds and PLINK options), then run the chunk."] + gapped(body).split("\n")
        return chunk, None
    steps = [l for l in lines if re.match(r"^# \d+\.", l) or (l.startswith("#    ") and l.strip() != "#")]
    chunk = ["# Write the code of this step yourself. The numbered lines say what to do."]
    for l in steps:
        chunk.append(l)
        if re.match(r"^# \d+\.", l):
            pass
    chunk += ["", "# Your code here.", "", "", "# Keep this line: it records your result and runs the self-check."]
    chunk += record_calls(lines)
    return chunk, gapped(body)


BULLET_OLD = re.compile(r"^- Every chunk is complete and ready to run\..*$")
BULLET_NEW = ("- You write the code of each step yourself. Each chunk lists what to do, and the course step linked above it "
              "explains the commands. If you are stuck, open the hint under the chunk: it shows the code with the key "
              "options and thresholds left as `___`.")


def build(text):
    out, lines, i = [], text.split("\n"), 0
    while i < len(lines):
        line = lines[i]
        if BULLET_OLD.match(line):
            out.append(BULLET_NEW)
            i += 1
            continue
        m = WHERE.match(line)
        if m:
            step, url, notebook = m.groups()
            out.append(f"**Course step {step}** explains this step: open the [step page]({url}) or the section "
                       f"\"Step {step}\" of `{notebook}` in your project. Write the code yourself in the chunk below. "
                       f"Use the folders of your dataset (`cfg`, `guided_path()`) and your thresholds (`cfg$thr`). "
                       f"If you are stuck, open the hint.")
            i += 1
            continue
        chunk = re.match(r"^```\{r (p[0-9]+-[0-9]+)\}$", line)
        if chunk:
            label = chunk.group(1)
            j = lines.index("```", i + 1)
            body = "\n".join(lines[i + 1:j])
            student, hint = student_chunk(label, body)
            out.append(line)
            out.extend(student)
            out.append("```")
            if hint is not None:
                out += ["", "<details>", "<summary>Hint: the code with gaps</summary>", "",
                        "Replace each `___` with the right option or threshold. The course step linked above explains them.",
                        "", "```r", hint, "```", "", "</details>"]
            i = j + 1
            continue
        out.append(line)
        i += 1
    return "\n".join(out)


def main():
    text = SOLUTION.read_text(encoding="utf-8")
    result = build(text)
    if "--check" in sys.argv:
        current = STUDENT.read_text(encoding="utf-8") if STUDENT.exists() else ""
        if current != result:
            sys.exit("practice/test_yourself.qmd is out of date: run scripts/author/make_practice_exercise.py")
        print("practice/test_yourself.qmd is up to date")
        return
    STUDENT.write_text(result, encoding="utf-8")
    print(f"Wrote {STUDENT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
