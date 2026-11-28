#!/usr/bin/env python3
"""Collect Claude Code quota, Antigravity quota, and today's Pi token usage as JSON."""

from __future__ import annotations

import concurrent.futures
import json
import os
import shutil
import subprocess
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


def parse_iso(ts: str | None) -> datetime | None:
    if not ts:
        return None
    try:
        return datetime.fromisoformat(ts.replace("Z", "+00:00"))
    except ValueError:
        return None


def format_reset_in(ts: str | None) -> str:
    dt = parse_iso(ts)
    if dt is None or dt.year <= 1971:
        return ""
    now = datetime.now(timezone.utc)
    delta = int((dt.astimezone(timezone.utc) - now).total_seconds())
    if delta <= 0:
        return "now"
    days, rem = divmod(delta, 86400)
    hours, rem = divmod(rem, 3600)
    mins = rem // 60
    if days > 0:
        return f"{days}d {hours}h"
    if hours > 0:
        return f"{hours}h {mins}m"
    if mins > 0:
        return f"{mins}m"
    return "<1m"


CLAUDE_CACHE_TTL_S = 900
CLAUDE_MIN_BACKOFF_S = 300


def _claude_cache_path() -> Path:
    base = Path(os.environ.get("XDG_CACHE_HOME") or (Path.home() / ".cache"))
    return base / "quickshell" / "claude-usage.json"


def _load_claude_cache() -> dict[str, Any]:
    path = _claude_cache_path()
    try:
        if path.exists():
            obj = json.loads(path.read_text(encoding="utf-8"))
            if isinstance(obj, dict):
                return obj
    except Exception:
        pass
    return {}


def _save_claude_cache(payload: dict[str, Any]) -> None:
    path = _claude_cache_path()
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".tmp")
        tmp.write_text(json.dumps(payload), encoding="utf-8")
        tmp.replace(path)
    except Exception:
        pass


def _parse_claude_buckets(data: dict[str, Any]) -> list[dict[str, Any]]:
    buckets: list[dict[str, Any]] = []
    five_hour = data.get("five_hour")
    if isinstance(five_hour, dict) and five_hour.get("utilization") is not None:
        used = max(0, min(100, round(float(five_hour["utilization"]))))
        buckets.append(
            {
                "label": "5h session",
                "usedPercent": used,
                "remainingPercent": 100 - used,
                "resetIn": format_reset_in(five_hour.get("resets_at")),
            }
        )

    seven_day = data.get("seven_day")
    if isinstance(seven_day, dict) and seven_day.get("utilization") is not None:
        used = max(0, min(100, round(float(seven_day["utilization"]))))
        buckets.append(
            {
                "label": "7d weekly",
                "usedPercent": used,
                "remainingPercent": 100 - used,
                "resetIn": format_reset_in(seven_day.get("resets_at")),
            }
        )
    return buckets


def fetch_claude() -> dict[str, Any]:
    creds_path = Path.home() / ".claude" / ".credentials.json"
    if not creds_path.exists():
        return {"available": False, "error": "Not signed in", "buckets": []}

    cache = _load_claude_cache()
    cached_data = cache.get("data") if isinstance(cache.get("data"), dict) else None
    fetched_at = float(cache.get("fetchedAt") or 0)
    retry_after = float(cache.get("retryAfter") or 0)
    now = time.time()

    if cached_data is not None and (now - fetched_at) < CLAUDE_CACHE_TTL_S:
        return {"available": True, "error": "", "buckets": _parse_claude_buckets(cached_data)}

    if now < retry_after:
        if cached_data is not None:
            return {"available": True, "error": "", "buckets": _parse_claude_buckets(cached_data)}
        wait_min = max(1, int((retry_after - now + 59) // 60))
        return {"available": False, "error": f"Rate limited (retry in {wait_min}m)", "buckets": []}

    try:
        creds = json.loads(creds_path.read_text(encoding="utf-8"))
        token = creds.get("claudeAiOauth", {}).get("accessToken")
        if not token:
            return {"available": False, "error": "No OAuth token", "buckets": []}

        req = urllib.request.Request(
            "https://api.anthropic.com/api/oauth/usage",
            headers={
                "Authorization": f"Bearer {token}",
                "anthropic-beta": "oauth-2025-04-20",
                "User-Agent": "claude-code/2.1.332",
            },
        )
        with urllib.request.urlopen(req, timeout=8) as resp:
            data = json.loads(resp.read().decode("utf-8"))

        _save_claude_cache({"fetchedAt": now, "retryAfter": 0, "data": data})
        return {"available": True, "error": "", "buckets": _parse_claude_buckets(data)}
    except urllib.error.HTTPError as exc:
        if exc.code == 429:
            retry_hdr = 0
            try:
                raw_ra = exc.headers.get("Retry-After") if exc.headers else None
                if raw_ra:
                    retry_hdr = int(float(raw_ra))
            except ValueError:
                retry_hdr = 0
            backoff = max(retry_hdr, CLAUDE_MIN_BACKOFF_S)
            _save_claude_cache(
                {
                    "fetchedAt": fetched_at,
                    "retryAfter": now + backoff,
                    "data": cached_data,
                }
            )
            if cached_data is not None:
                return {"available": True, "error": "", "buckets": _parse_claude_buckets(cached_data)}
            wait_min = max(1, int((backoff + 59) // 60))
            return {"available": False, "error": f"Rate limited (retry in {wait_min}m)", "buckets": []}
        return {"available": False, "error": f"HTTP {exc.code}", "buckets": []}
    except Exception as exc:
        if cached_data is not None:
            return {"available": True, "error": "", "buckets": _parse_claude_buckets(cached_data)}
        return {"available": False, "error": str(exc)[:80], "buckets": []}


def fetch_antigravity() -> dict[str, Any]:
    agy_bin = shutil.which("agy")
    if not agy_bin:
        return {"available": False, "error": "agy not installed", "groups": []}
    try:
        proc = subprocess.run(
            [agy_bin, "--output-format", "json", "-p", "/usage"],
            capture_output=True,
            text=True,
            timeout=12,
            check=False,
        )
        if proc.returncode != 0:
            err = (proc.stderr or proc.stdout or "agy failed").strip().splitlines()
            return {"available": False, "error": (err[-1] if err else "agy failed")[:80], "groups": []}

        payload = json.loads(proc.stdout)
        raw_groups = payload.get("command", {}).get("data", {}).get("groups", [])
        groups: list[dict[str, Any]] = []

        for grp in raw_groups:
            if not isinstance(grp, dict):
                continue
            name = str(grp.get("name") or "Unknown")
            buckets: list[dict[str, Any]] = []
            for b in grp.get("buckets", []):
                if not isinstance(b, dict):
                    continue
                frac = b.get("remaining_fraction")
                if frac is None:
                    continue
                rem = max(0, min(100, round(float(frac) * 100)))
                used = 100 - rem
                win = str(b.get("window") or "").lower()
                label = "5h limit" if win == "5h" else ("Weekly" if win == "weekly" else str(b.get("name") or win))
                buckets.append(
                    {
                        "label": label,
                        "usedPercent": used,
                        "remainingPercent": rem,
                        "resetIn": format_reset_in(b.get("reset_time")),
                    }
                )
            if buckets:
                buckets.sort(key=lambda item: (0 if "5h" in item["label"].lower() else 1, item["label"]))
                groups.append({"name": name, "buckets": buckets})

        return {"available": True, "error": "", "groups": groups}
    except subprocess.TimeoutExpired:
        return {"available": False, "error": "Timed out", "groups": []}
    except Exception as exc:
        return {"available": False, "error": str(exc)[:80], "groups": []}


def read_today_pi() -> dict[str, Any]:
    usage_path = Path.home() / ".pi" / "agent" / "usage.jsonl"
    if not usage_path.exists():
        return {"available": False, "requests": 0, "tokens": 0, "cost": 0.0, "models": []}

    today_local = datetime.now().astimezone().date()
    requests = 0
    tokens = 0
    cost = 0.0
    by_model: dict[str, dict[str, Any]] = {}

    try:
        with usage_path.open("r", encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line:
                    continue
                try:
                    rec = json.loads(line)
                except json.JSONDecodeError:
                    continue
                dt = parse_iso(rec.get("timestamp"))
                if dt is None or dt.astimezone().date() != today_local:
                    continue

                req_tokens = int(rec.get("total") or 0)
                req_cost = float(rec.get("cost") or 0.0)
                model = str(rec.get("model") or "unknown")

                requests += 1
                tokens += req_tokens
                cost += req_cost

                slot = by_model.setdefault(model, {"model": model, "tokens": 0, "cost": 0.0, "requests": 0})
                slot["tokens"] += req_tokens
                slot["cost"] += req_cost
                slot["requests"] += 1

        models = sorted(by_model.values(), key=lambda m: (m["cost"], m["tokens"]), reverse=True)[:4]
        for m in models:
            m["cost"] = round(m["cost"], 4)

        return {
            "available": True,
            "requests": requests,
            "tokens": tokens,
            "cost": round(cost, 4),
            "models": models,
        }
    except Exception:
        return {"available": False, "requests": 0, "tokens": 0, "cost": 0.0, "models": []}


def main() -> None:
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        f_claude = pool.submit(fetch_claude)
        f_agy = pool.submit(fetch_antigravity)
        f_pi = pool.submit(read_today_pi)

        claude = f_claude.result()
        agy = f_agy.result()
        today = f_pi.result()

    max_used = 0
    for b in claude.get("buckets", []):
        max_used = max(max_used, int(b.get("usedPercent", 0)))
    for g in agy.get("groups", []):
        for b in g.get("buckets", []):
            max_used = max(max_used, int(b.get("usedPercent", 0)))

    result = {
        "fetchedAt": datetime.now().astimezone().strftime("%H:%M"),
        "maxUsedPercent": max_used,
        "claude": claude,
        "antigravity": agy,
        "today": today,
    }
    print(json.dumps(result))


if __name__ == "__main__":
    main()
