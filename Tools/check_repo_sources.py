#!/usr/bin/env python3
"""Check Genesis custom source repo manifests (index.json) and verify links/scripts."""

import argparse
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_UA = (
    "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) "
    "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
)


def probe_url(url: str, timeout: int = 12) -> tuple[int, int, str]:
    start = time.monotonic()
    req = urllib.request.Request(url, headers={"User-Agent": DEFAULT_UA})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            body = resp.read(8192).decode("utf-8", errors="ignore")
            ms = int((time.monotonic() - start) * 1000)
            return resp.status, ms, body
    except urllib.error.HTTPError as err:
        ms = int((time.monotonic() - start) * 1000)
        body = err.read(8192).decode("utf-8", errors="ignore")
        return err.code, ms, body
    except Exception as err:
        ms = int((time.monotonic() - start) * 1000)
        return 0, ms, str(err)


def is_challenge(status: int, body: str) -> bool:
    if status not in (403, 503, 429):
        return False
    low = body.lower()
    markers = ("just a moment", "cf-challenge", "challenges.cloudflare.com", "verify you are human")
    return any(m in low for m in markers)


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate a Genesis index.json source repo.")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--repo", help="HTTP(S) URL to a Genesis repo index.json")
    group.add_argument("--file", help="Path to a local Genesis index.json file")
    args = parser.parse_args()

    if args.file:
        with open(args.file, "r", encoding="utf-8") as f:
            manifest = json.load(f)
        base_url = ""
    else:
        status, ms, body = probe_url(args.repo)
        if not (200 <= status < 300):
            print(f"[FAIL] Could not load repo manifest ({args.repo}): HTTP {status} ({ms}ms)")
            return 1
        manifest = json.loads(body)
        base_url = args.repo

    sources = manifest.get("sources", [])
    print(f"Repo: {manifest.get('name', 'Unnamed')} ({len(sources)} source entries)")
    failures = 0

    for entry in sources:
        name = entry.get("name", entry.get("id", "Unknown"))
        site = entry.get("baseUrl", "")
        script_url = entry.get("scriptUrl", "")
        if script_url and base_url:
            script_url = urllib.parse.urljoin(base_url, script_url)

        site_status, site_ms, site_body = probe_url(site) if site else (0, 0, "missing baseUrl")
        if 200 <= site_status < 400:
            site_state = f"OK ({site_status}, {site_ms}ms)"
        elif is_challenge(site_status, site_body):
            site_state = f"NEEDS_WEBVIEW (HTTP {site_status}, {site_ms}ms)"
        else:
            site_state = f"FAIL ({site_status or site_body})"
            failures += 1

        script_state = "none"
        if script_url:
            sc_status, sc_ms, sc_body = probe_url(script_url)
            if 200 <= sc_status < 300 and ("var source" in sc_body or "source" in sc_body):
                script_state = f"OK ({sc_ms}ms)"
            else:
                script_state = f"FAIL ({sc_status})"
                failures += 1

        print(f"  - {name}: baseUrl={site_state} | script={script_state}")

    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
