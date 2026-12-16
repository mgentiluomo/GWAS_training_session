# Workbook extras

The lab workbooks (`scripts/workbook/`) are built from `site_content/`. A module can add workbook extras: values to record, what to look at, exercises and troubleshooting tables. They are written by hand, because the lessons do not hold them.

Extras live in `docs/workbook/module_<key>.json`, where the key is `00` to `07`, `A` or `P`. The file is optional: a module without it still gets a workbook. `module_03.json` is a complete worked example for sample quality control.

## Schema

All fields are optional. Every text is Markdown: write file names and commands in backticks, as in the lessons. A file name that exists in the repository becomes a link to GitHub.

```json
{
  "session_plan": {
    "time": "About 70 minutes.",
    "you_produce": "What the student has at the end of the session.",
    "before_you_start": ["One item of the checklist.", "Another item."]
  },
  "steps": {
    "3.2": {
      "goal": "Replaces the What we do text of the step.",
      "record": [{"label": "Wells removed", "expected": "42", "unit": "wells"}],
      "look_at": "What to look at in the output: where on the screen, which file to open.",
      "exercises": [{"question": "...", "answer": "...", "kind": "run"}],
      "troubleshooting": [{"symptom": "...", "cause": "...", "fix": "..."}]
    }
  },
  "lab_report": "Instructions for a lab report of one page at the end of the module."
}
```

| Field | Where it is printed |
| --- | --- |
| `session_plan.time` | Session plan on the cover. Without it, the first sentence of "How long it takes" in the module overview. |
| `session_plan.you_produce` | Session plan on the cover. |
| `session_plan.before_you_start` | Checklist with empty tick boxes on the cover. Without it, a short list made from the module prerequisites. |
| `steps.<id>.goal` | "Goal" of the card, in place of the What we do block. |
| `steps.<id>.record` | "Record your result": a table with the label, an empty cell for handwriting and the unit. Every field is repeated on the results sheet, and its `expected` value goes to the answer key. |
| `steps.<id>.look_at` | "Look at", before "Check your output". |
| `steps.<id>.exercises` | "Exercises", numbered across the module (E3.1, E3.2 ...). `kind` is `run` (type a command), `interpret` (read an output) or `predict` (guess before running). The answers go to the answer key. |
| `steps.<id>.troubleshooting` | A table Symptom, Likely cause, What to do, before the troubleshooting text of the lesson. |
| `lab_report` | After the results sheet. |

The step id is the course step number, for example `3.2` or `A.7`.

## Writing rules

- Take every number from the lesson: the expected result block, the threshold tables and the recap. Never invent a count. Write "about" for a rounded value, as the lesson does.
- An exercise asks for something that the student can do or see in the lab. It does not repeat the quick check of the step, which stays on the website.
- A command in an exercise uses only objects that the step creates in the R session, so that it works right after the step.
- Troubleshooting rows quote the message as R or PLINK prints it, in backticks.
- UK English, short sentences, no em dash.
