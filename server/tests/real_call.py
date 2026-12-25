"""Makes the real Prism calls and records the first reply. Costs money: 11 calls, under Rs 0.10.

From server/:  uv run -q --env-file <main repo>/.env python tests/real_call.py
"""

import asyncio
import json
import statistics
import sys
from pathlib import Path

import httpx

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from rerack import sarvam  # noqa: E402
from rerack.app import app  # noqa: E402

RECORDED = Path(__file__).resolve().parent / "recorded"
RUNS = 10


async def main(recorded: Path = RECORDED):
    request = json.loads((RECORDED / "reroute_request.json").read_text())
    swapped = request | {
        "questions": {name: dict(reversed(options.items())) for name, options in request["questions"].items()}
    }

    replies = []

    async def record(response):
        # The first reply of this run replaces any older recording.
        if response.status_code == 200 and not replies:
            replies.append(await response.aread())
            (recorded / "prism_reroute.json").write_bytes(replies[0])

    sarvam.http.event_hooks = {"response": [record]}
    logged_before = len(sarvam.USAGE_LOG.read_text().splitlines()) if sarvam.USAGE_LOG.exists() else 0

    results = []
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://local") as client:
        for number, body in enumerate([request] * RUNS + [swapped], start=1):
            response = await client.post("/sarvam/reroute", json=body)
            if response.status_code != 200:
                # Stop at the first failure, so a 402 is never followed by another call.
                sys.exit(f"Call {number} failed, stopping: {response.status_code} {response.text}")
            results.append(response.json())

    *runs, other_order = results
    lines = [json.loads(line) for line in sarvam.USAGE_LOG.read_text().splitlines()[logged_before:]]
    latencies = [run["latency_ms"] for run in runs]
    print(f"latency_ms over {RUNS} runs: median {statistics.median(latencies)}, slowest {max(latencies)}, all {latencies}")
    print(f"input tokens per call: {sorted({line['input_tokens'] for line in lines})}")
    print(f"cost of {len(lines)} calls: Rs {sum(line['inr'] for line in lines):.6f}")
    for name, options in request["questions"].items():
        picks = [run["answers"][name]["choice"] for run in runs]
        print(f"\n{name}: {picks[0]} ({'same in all runs' if len(set(picks)) == 1 else f'varied: {picks}'})")
        for option in options:
            print(f"  {runs[0]['answers'][name]['probabilities'][option]:.4f}  {option}")
        swapped_pick = other_order["answers"][name]["choice"]
        print(f"  options swapped: {swapped_pick} ({'unchanged' if swapped_pick == picks[0] else 'CHANGED'})")


if __name__ == "__main__":
    asyncio.run(main())
