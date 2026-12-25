"""The one place that talks to Sarvam."""

import json
import logging
import os
import time
from pathlib import Path

import httpx
from sarvamai import AsyncSarvamAI
from sarvamai.core.api_error import ApiError

# Rupees. Tokens are priced per million, Extract per page.
PRICES = {
    "sarvam-prism": {"in": 4, "out": 0},
    "sarvam-105b": {"in": 10, "out": 25},
    "extract-basic": {"page": 1},
}
USAGE_LOG = Path(__file__).resolve().parents[1] / "usage.jsonl"
TIMEOUT_S = 5

log = logging.getLogger(__name__)

# One client for the life of the process, so calls can reuse the connection.
http = httpx.AsyncClient()


class Failure(Exception):
    """An error the app is told about, in the contract's shape."""

    CODES = {
        "out_of_credits": (402, "Sarvam credits ran out."),
        "bad_request": (422, "The request is not valid."),
        "rate_limited": (429, "Sarvam is busy. Try again shortly."),
        "bad_answer": (502, "Sarvam did not give a usable answer."),
        "no_key": (503, "The Sarvam key is missing or was not accepted."),
        "timeout": (504, "Sarvam did not answer in time."),
    }

    def __init__(self, code: str):
        self.status, self.message = self.CODES[code]
        self.code = code


# Anything Sarvam answers with that is not listed here is a bad_answer.
_BY_SARVAM_STATUS = {401: "no_key", 402: "out_of_credits", 403: "no_key", 429: "rate_limited"}


def _log_cost(route: str, model: str, status: int | None, ms: int, input_tokens: int = 0, output_tokens: int = 0):
    price = PRICES[model]
    line = {
        "at": time.time(),
        "route": route,
        "model": model,
        "status": status,
        "input_tokens": input_tokens,
        "output_tokens": output_tokens,
        "pages": 0,
        "inr": round((input_tokens * price["in"] + output_tokens * price["out"]) / 1_000_000, 9),
        "ms": ms,
    }
    with USAGE_LOG.open("a", encoding="utf-8") as file:
        file.write(json.dumps(line) + "\n")


async def decide(route: str, state: dict, questions: dict):
    """One Prism request, never retried. Returns the answers and the milliseconds spent waiting."""
    key = os.environ.get("SARVAM_API_KEY", "").strip()
    if not key:
        raise Failure("no_key")
    model = "sarvam-prism"
    status, usage = None, None
    started = time.perf_counter()
    # Exceptions are not chained or printed: they can carry the key, the state or Sarvam's raw body.
    try:
        client = AsyncSarvamAI(api_subscription_key=key, httpx_client=http)
        reply = await client.decisions.create(
            model=model,
            state=state,
            questions=questions,
            request_options={"timeout_in_seconds": TIMEOUT_S, "max_retries": 0},
        )
        status, usage = 200, reply.usage
    except httpx.TimeoutException:
        raise Failure("timeout") from None
    except ApiError as error:
        status = error.status_code
        if status == 422:
            detail = error.body.get("error") if isinstance(error.body, dict) else None
            detail = detail if isinstance(detail, dict) else {}
            log.warning("Sarvam refused the request: message=%s param=%s", detail.get("message"), detail.get("param"))
        raise Failure(_BY_SARVAM_STATUS.get(status, "bad_answer")) from None
    except Exception as error:
        log.warning("Sarvam call failed: %s", type(error).__name__)
        raise Failure("bad_answer") from None
    finally:
        ms = round((time.perf_counter() - started) * 1000)
        tokens = (usage.input_tokens, usage.output_tokens) if usage else (0, 0)
        _log_cost(route, model, status, ms, *tokens)
    return reply.answers, ms
