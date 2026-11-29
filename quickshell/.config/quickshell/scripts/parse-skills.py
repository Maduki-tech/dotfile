#!/usr/bin/env python3
"""Discover and parse agent skills (SKILL.md) into JSON for the Quickshell Skills drawer."""

from __future__ import annotations

import json
import os
import re
from pathlib import Path
from typing import Any


SKILL_DIRS = [
    ("~/.agents/skills", Path.home() / ".agents" / "skills"),
    ("~/.pi/agent/skills", Path.home() / ".pi" / "agent" / "skills"),
    ("~/.claude/skills", Path.home() / ".claude" / "skills"),
]

CATEGORY_ORDER = [
    "Workflow",
    "Coding",
    "Writing & Docs",
    "Research & Learning",
    "Tools & Meta",
]

EXPLICIT_CATEGORIES = {
    # Workflow & planning
    "ask-matt": "Workflow",
    "chief-of-staff": "Workflow",
    "claude-handoff": "Workflow",
    "grill-me": "Workflow",
    "grill-with-docs": "Workflow",
    "grilling": "Workflow",
    "handoff": "Workflow",
    "loop-me": "Workflow",
    "orchestrator": "Workflow",
    "orchestrator-worker": "Workflow",
    "retro": "Workflow",
    "to-questionnaire": "Workflow",
    "to-spec": "Workflow",
    "to-tickets": "Workflow",
    "triage": "Workflow",
    "wayfinder": "Workflow",
    # Coding & architecture
    "code-review": "Coding",
    "codebase-design": "Coding",
    "diagnosing-bugs": "Coding",
    "domain-modeling": "Coding",
    "git-guardrails-claude-code": "Coding",
    "implement": "Coding",
    "implement-spec": "Coding",
    "improve-codebase-architecture": "Coding",
    "migrate-to-shoehorn": "Coding",
    "pr": "Coding",
    "prototype": "Coding",
    "setup-matt-pocock-skills": "Coding",
    "setup-pre-commit": "Coding",
    "setup-ts-deep-modules": "Coding",
    "tdd": "Coding",
    "wizard": "Coding",
    # Writing & documents
    "blog-post": "Writing & Docs",
    "docx": "Writing & Docs",
    "pdf": "Writing & Docs",
    "pptx": "Writing & Docs",
    "unslop": "Writing & Docs",
    "writing-beats": "Writing & Docs",
    "writing-for-agents": "Writing & Docs",
    "writing-fragments": "Writing & Docs",
    "writing-shape": "Writing & Docs",
    "xlsx": "Writing & Docs",
    # Research & learning
    "deep-research": "Research & Learning",
    "obsidian-vault": "Research & Learning",
    "research": "Research & Learning",
    "scaffold-exercises": "Research & Learning",
    "teach": "Research & Learning",
    "wait-what": "Research & Learning",
    # Tools & meta
    "skill-creator": "Tools & Meta",
    "superwhisper": "Tools & Meta",
}


def unquote_yaml_scalar(value: str) -> str:
    s = value.strip()
    if len(s) >= 2 and s[0] == '"' and s[-1] == '"':
        try:
            return json.loads(s)
        except json.JSONDecodeError:
            return s[1:-1].replace('\\"', '"').replace("\\n", " ")
    if len(s) >= 2 and s[0] == "'" and s[-1] == "'":
        return s[1:-1].replace("''", "'")
    return s


def parse_frontmatter(text: str) -> tuple[dict[str, str], str]:
    """Parse minimal YAML frontmatter without external dependencies."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return {}, text

    end_idx = -1
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            end_idx = i
            break
    if end_idx == -1:
        return {}, text

    fm_lines = lines[1:end_idx]
    body = "\n".join(lines[end_idx + 1 :])
    meta: dict[str, str] = {}

    i = 0
    while i < len(fm_lines):
        line = fm_lines[i]
        m = re.match(r"^([A-Za-z0-9_-]+)\s*:\s*(.*)$", line)
        if not m:
            i += 1
            continue
        key, raw_val = m.group(1).strip(), m.group(2).strip()

        if raw_val in (">", ">-", "|", "|-"):
            block_lines: list[str] = []
            i += 1
            while i < len(fm_lines):
                nxt = fm_lines[i]
                if nxt.startswith((" ", "\t")) or nxt.strip() == "":
                    block_lines.append(nxt.strip())
                    i += 1
                else:
                    break
            meta[key] = " ".join(p for p in block_lines if p).strip()
            continue

        # Handle indented continuation lines for unquoted scalars
        parts = [raw_val] if raw_val else []
        i += 1
        while i < len(fm_lines) and fm_lines[i].startswith((" ", "\t")):
            stripped = fm_lines[i].strip()
            if stripped:
                parts.append(stripped)
            i += 1
        meta[key] = unquote_yaml_scalar(" ".join(parts))

    return meta, body


def extract_heading(body: str, fallback_name: str) -> str:
    for line in body.splitlines():
        s = line.strip()
        if s.startswith("# "):
            heading = s[2:].strip()
            # Strip inline markdown formatting
            heading = re.sub(r"[`*_]", "", heading).strip()
            if heading:
                return heading
    return " ".join(word.capitalize() for word in re.split(r"[-_]+", fallback_name) if word)


def extract_fallback_description(body: str) -> str:
    for para in re.split(r"\n\s*\n", body):
        cleaned = " ".join(line.strip() for line in para.splitlines() if line.strip())
        if not cleaned or cleaned.startswith(("#", "-", "*", "```", "|", ">")):
            continue
        return re.sub(r"[`*_]", "", cleaned)[:240]
    return ""


def infer_category(name: str, description: str) -> str:
    if name in EXPLICIT_CATEGORIES:
        return EXPLICIT_CATEGORIES[name]

    blob = f"{name} {description}".lower()
    if any(w in blob for w in ("write", "writing", "prose", "blog", "docx", "pdf", "pptx", "xlsx", "document")):
        return "Writing & Docs"
    if any(w in blob for w in ("research", "vault", "wiki", "teach", "learn", "study", "notes")):
        return "Research & Learning"
    if any(w in blob for w in ("test", "tdd", "bug", "debug", "refactor", "code", "git", "pr ", "pull request", "architecture")):
        return "Coding"
    if any(w in blob for w in ("plan", "spec", "ticket", "grill", "handoff", "orchestrat", "triage", "retro", "workflow")):
        return "Workflow"
    return "Tools & Meta"


def display_home_path(path: Path) -> str:
    home = str(Path.home())
    raw = str(path)
    if raw.startswith(home + "/"):
        return "~" + raw[len(home) :]
    return raw


def discover_skills() -> dict[str, Any]:
    skills: list[dict[str, Any]] = []
    seen_names: set[str] = set()
    seen_realpaths: set[str] = set()
    sources_used: list[str] = []

    for label, base_dir in SKILL_DIRS:
        if not base_dir.is_dir():
            continue

        try:
            entries = sorted(base_dir.iterdir(), key=lambda p: p.name.lower())
        except OSError:
            continue

        found_in_dir = False
        for entry in entries:
            if entry.name.startswith("."):
                continue
            skill_md = entry / "SKILL.md"
            if not skill_md.is_file():
                continue

            real_key = os.path.realpath(skill_md)
            if real_key in seen_realpaths:
                continue

            try:
                text = skill_md.read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue

            meta, body = parse_frontmatter(text)
            name = (meta.get("name") or entry.name).strip()
            if name.lower() in seen_names:
                continue

            seen_names.add(name.lower())
            seen_realpaths.add(real_key)
            found_in_dir = True

            heading = extract_heading(body, name)
            description = (meta.get("description") or extract_fallback_description(body)).strip()
            # Collapse any stray whitespace in descriptions
            description = re.sub(r"\s+", " ", description)
            category = infer_category(name, description)
            manual_only = meta.get("disable-model-invocation", "").lower() == "true"

            skills.append(
                {
                    "name": name,
                    "title": heading,
                    "description": description,
                    "category": category,
                    "path": str(skill_md),
                    "displayPath": display_home_path(skill_md),
                    "source": label,
                    "manualOnly": manual_only,
                }
            )

        if found_in_dir:
            sources_used.append(label)

    skills.sort(key=lambda s: (s["name"].lower(), s["title"].lower()))

    present = {s["category"] for s in skills}
    categories = ["All"] + [c for c in CATEGORY_ORDER if c in present]
    for c in sorted(present):
        if c not in categories:
            categories.append(c)

    return {
        "source": ", ".join(sources_used) if sources_used else "~/.agents/skills",
        "categories": categories,
        "skills": skills,
    }


def main() -> None:
    print(json.dumps(discover_skills(), ensure_ascii=False))


if __name__ == "__main__":
    main()
