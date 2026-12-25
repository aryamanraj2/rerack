# M0-B: server and the first real Prism call

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m0-b`
**Simulator:** none. You do not need one.

## Goal

A small FastAPI server with `/health` and `/sarvam/reroute`, where the second one asks Sarvam Prism a real question and gets a real answer. This proves our most important model call before anything is built on it.

## You may touch

- `server/`
- `scripts/run_server.sh`

## Read before writing any Sarvam code

Docs beat memory. Fetch these with `curl -sSL`:

- https://docs.sarvam.ai/api/token-factory/decisions-api.md
- https://docs.sarvam.ai/api/token-factory/models/sarvam-prism.md
- https://docs.sarvam.ai/api/getting-started/errors-troubleshooting.md

What the orchestrator already confirmed on Dec 25:

- `POST https://api.sarvam.ai/v2/systemone`, header `api-subscription-key`.
- SDK: `AsyncSarvamAI(api_subscription_key=...).decisions.create(model="sarvam-prism", state=..., questions=..., request_options=...)`. `sarvamai` 0.1.52 is on PyPI and is already in `server/uv.lock`.
- A question accepts only `type`, `instructions` and `criteria`. Any other key returns 422. `temperature` and similar return 422.
- A `choice` needs 2 to 255 options and returns `choice`, `confidence` and `probabilities`. We use `probabilities[choice]` and drop `confidence`, because `confidence` is rescaled.
- Price is Rs 4 per 1M input tokens. Output is free.
- 403 means a bad or missing key. 402 means no credits. 429, 502 and 503 may be retried in general, but **not** on this route, because the app has already moved on by then.

If the API behaves differently from the docs, trust the API and write it in your report.

## Skills

| Stage | Use | Take from it |
|---|---|---|
| Every route, the error mapping and the cost log | `superpowers:test-driven-development` | the test list below is your order of work. Watch each one fail first |
| An SDK or API surprise | `superpowers:systematic-debugging` | read the SDK source in `server/.venv` before changing our code |
| Code is complete | `ponytail:ponytail-review` | three files should be enough. Cut what is not needed |
| Before the report | `superpowers:requesting-code-review` | ask the reviewer to try to leak the key, and to break the validation |

There are no iOS skills in this brief. If a skill about the Claude API or AI SDKs offers itself, skip it. This is Sarvam, and its own docs are the source.

## Setup that exists

`server/pyproject.toml` and `server/uv.lock` are there. Use `uv` only: `uv sync`, `uv run`. Python 3.12 or newer. Add a dependency only if it is truly needed, and say why.

## Build

Keep it to a few files:

- `server/rerack/app.py`: the FastAPI app, the routes, the error handler.
- `server/rerack/sarvam.py`: the one place that talks to Sarvam. Holds the client, timeouts, error mapping and the cost log.
- `server/rerack/shared.py`: loads `data/enums.json` and `data/config.json` once, by a path relative to the file, not the working folder.
- `server/tests/`: tests and `server/tests/recorded/*.json`.

### `GET /health`

Exactly as in the contract. `sarvam_key` is true when the variable is set and not empty. It must not call Sarvam.

### `POST /sarvam/reroute`

Request and response exactly as in `docs/CONTRACTS.md` section 5.

- Pydantic models with `extra="forbid"`. Question names must be `occupied`, `queue` or `broken`. Each has 2 to `prism.max_moves` options. Option ids up to 120 characters, option texts up to 300, whole body up to 32 KB. At least one question. Anything else is 422 `bad_request` in our error shape, not FastAPI's default shape.
- `state` is validated too, but be lenient on list lengths up to 50.
- One Prism request holds all questions. Each is a `choice` with these instructions, one per button:
  - `occupied`: "Someone is using the station for the blocked lift and should be done in about 10 minutes. Which change to the rest of this workout would this lifter prefer?"
  - `queue`: the same, with "There is a queue for the station, about 20 minutes."
  - `broken`: the same, with "The station is broken and will not be back today."
  Take the minutes from `config.json`, so the text follows the config.
- `criteria` is the option id to text map from the request, unchanged.
- Server timeout 5 seconds, zero retries. Look up how the SDK's `RequestOptions` spells both. The app has its own 700 ms limit and will have used the local ranking by then.
- Check the answer before passing it on: every question answered, `choice` is one of the ids sent, probabilities cover the same ids, each between 0 and 1. Otherwise 502 `bad_answer`.
- `latency_ms` is the time spent waiting on Sarvam, as a whole number.

### Errors

One exception type and one handler that produces the contract's error shape. Map as in the contract table. A 422 from Sarvam means our request was wrong, so return 502 `bad_answer` and log Sarvam's `message` and `param`. Never put Sarvam's raw body in our response.

### Cost log

Append one JSON line per Sarvam call to `server/usage.jsonl` (ignored by git), including failed calls:

```json
{"at": 1798200000.1, "route": "reroute", "model": "sarvam-prism", "status": 200, "input_tokens": 153, "output_tokens": 0, "pages": 0, "inr": 0.000612, "ms": 240}
```

Prices live in one small table at the top of `sarvam.py`: Prism 4 in and 0 out, 105B 10 in and 25 out, per 1M tokens, Extract basic Rs 1 a page. Never log the key, the state or a note.

### `scripts/run_server.sh`

Starts uvicorn on `127.0.0.1:8000`, one worker. The port can be changed with `PORT`. It must work from any folder and from a worktree. The key is in `.env` in the **main** repo folder, not in the worktree, so find it like this and pass it with `uv run --env-file` when the file exists:

```bash
main="$(cd "$(git rev-parse --path-format=absolute --git-common-dir)/.." && pwd)"
```

With no `.env` the server still starts and `/health` says `sarvam_key: false`. Never echo the key and never use `set -x`.

## Tests

`uv run pytest` with no network and no key. Drive the real SDK against `httpx.MockTransport` through the SDK's `httpx_client` argument, so the parsing is tested as well. Cover:

- health with and without a key
- a good answer with three questions, matching the contract shape
- a request with one option, five options, an unknown button, an extra field, an empty body, and an oversized body: all 422 `bad_request`
- Sarvam 402, 429, 403, 422, 500 and a timeout, each giving the right status and code, and each called exactly **once**
- a reply with a missing question, an unknown choice, and probabilities that do not match: 502
- no key: 503 `no_key` and no call made
- the cost line is right for a known token count, and contains neither the key nor the state

## The real call

Only when `/health` says `sarvam_key: true`:

1. Send the exact example request from the contract, extended with `queue` and `broken` questions that have sensible options. Save the raw Sarvam reply as `server/tests/recorded/prism_reroute.json` and make one test use it.
2. Run it 10 times, one after another. Report the median and the slowest `latency_ms`, the token count, and the total cost in rupees.
3. Swap the option order once and say whether the answer changed.
4. Say what Prism picked for each button and whether a regular gym-goer would agree. Be honest. A weak answer is useful to know tonight.

That is about 11 calls and well under Rs 0.10. Do not make more than 20 real calls.

If the key is missing, do everything else, mark the status "partly done", and give the one command the orchestrator should run later.

## Acceptance checks

1. `cd server && uv run pytest -q`: all pass. Give the number and the time.
2. `scripts/run_server.sh` from the worktree root and from `/`, then `curl -s localhost:8000/health`. If port 8000 is taken, use `PORT=8010`. Do not kill a process you did not start.
3. The real call results above, or "key missing".
4. `git status --short` shows no `.env`, `.venv` or `usage.jsonl`, and `git diff` plus the new files contain no key.

## Out of scope

The WebSocket, `/sarvam/note`, `/sarvam/tag`, `/sarvam/tub`, a database, auth, Docker, deployment.
