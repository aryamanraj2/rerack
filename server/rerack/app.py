import os
import time
from typing import Annotated, Literal

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field, ValidationError

from rerack import sarvam
from rerack.shared import CONFIG

MAX_BODY_BYTES = 32 * 1024

_timing = CONFIG["timing"]
_ASK = " Which change to the rest of this workout would this lifter prefer?"
INSTRUCTIONS = {
    "occupied": "Someone is using the station for the blocked lift and should be done in about "
    f"{_timing['occupied_minutes']} minutes." + _ASK,
    "queue": f"There is a queue for the station, about {_timing['queue_minutes']} minutes." + _ASK,
    "broken": "The station is broken and will not be back today." + _ASK,
}


class Strict(BaseModel):
    model_config = ConfigDict(extra="forbid", allow_inf_nan=False, strict=True)


class Remaining(Strict):
    lift: str
    muscle: str
    sets_left: int
    needs: list[str] = Field(max_length=50)


class TakenStation(Strict):
    station: str
    # Swift leaves nil values out, so every optional one has a default.
    free_in_minutes: int | float | None = None


class RecentMove(Strict):
    reason: str
    move: str
    kept: bool


class State(Strict):
    remaining: list[Remaining] = Field(max_length=50)
    blocked_lift: str
    taken: list[TakenStation] = Field(max_length=50)
    minutes_left: int | float | None = None
    avoid: list[str] = Field(max_length=50)
    recent_moves: list[RecentMove] = Field(max_length=50)


OptionId = Annotated[str, Field(min_length=1, max_length=120)]
OptionText = Annotated[str, Field(min_length=1, max_length=300)]
Options = Annotated[dict[OptionId, OptionText], Field(min_length=2, max_length=CONFIG["prism"]["max_moves"])]


class Reroute(Strict):
    state: State
    questions: dict[Literal["occupied", "queue", "broken"], Options] = Field(min_length=1)


app = FastAPI(title="ReRack")


@app.exception_handler(sarvam.Failure)
async def failed(request: Request, failure: sarvam.Failure):
    return JSONResponse({"error": {"code": failure.code, "message": failure.message}}, failure.status)


@app.get("/health")
async def health():
    return {"ok": True, "sarvam_key": bool(os.environ.get("SARVAM_API_KEY", "").strip()), "server_time": time.time()}


@app.post("/sarvam/reroute")
async def reroute(request: Request):
    # Read by hand: every refusal, size included, has to come out in our error shape.
    raw = await request.body()
    # Requiring JSON stops a web page from spending credits with a plain cross-site post.
    if len(raw) > MAX_BODY_BYTES or not request.headers.get("content-type", "").lower().startswith("application/json"):
        raise sarvam.Failure("bad_request")
    try:
        body = Reroute.model_validate_json(raw)
    except ValidationError:
        raise sarvam.Failure("bad_request") from None

    reply, latency_ms = await sarvam.decide(
        "reroute",
        body.state.model_dump(),
        {
            name: {"type": "choice", "instructions": INSTRUCTIONS[name], "criteria": options}
            for name, options in body.questions.items()
        },
    )
    answers = {}
    for name, options in body.questions.items():
        answer = reply.get(name)
        if not (
            answer is not None
            and answer.type == "choice"
            and answer.choice in options
            and answer.probabilities.keys() == options.keys()
            and all(0 <= probability <= 1 for probability in answer.probabilities.values())
        ):
            raise sarvam.Failure("bad_answer")
        answers[name] = {"choice": answer.choice, "probabilities": answer.probabilities}
    return {"answers": answers, "latency_ms": latency_ms}
