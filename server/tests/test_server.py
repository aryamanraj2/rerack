import asyncio
import copy
import json
from pathlib import Path
from types import SimpleNamespace

import httpx
import pytest

from rerack import sarvam
from rerack.app import app

RECORDED = Path(__file__).parent / "recorded"
REQUEST = json.loads((RECORDED / "reroute_request.json").read_text())
KEY = "sk_test_not_a_real_key"


def call(method, path, **kwargs):
    async def go():
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://test") as client:
            return await client.request(method, path, **kwargs)

    return asyncio.run(go())


def reroute(body=REQUEST):
    return call("POST", "/sarvam/reroute", json=body)


def prism_reply(questions=REQUEST["questions"]):
    """A reply in the documented shape: the first option of every question wins."""
    answers = {}
    for name, options in questions.items():
        first, *rest = options
        probabilities = {first: 0.8, **{other: round(0.2 / len(rest), 6) for other in rest}}
        answers[name] = {"type": "choice", "choice": first, "confidence": 0.6, "probabilities": probabilities}
    return {"model": "sarvam-prism", "answers": answers, "usage": {"input_tokens": 153, "output_tokens": 0}}


@pytest.fixture(autouse=True)
def fake(monkeypatch, tmp_path):
    """Stands in for api.sarvam.ai under the real SDK. No test can reach the network."""
    api = SimpleNamespace(calls=[], status=200, body=prism_reply(), content=None, error=None,
                          usage_log=tmp_path / "usage.jsonl")

    def handler(request):
        api.calls.append(request)
        if api.error:
            raise api.error
        if api.content is not None:
            return httpx.Response(api.status, content=api.content)
        return httpx.Response(api.status, json=api.body)

    monkeypatch.setenv("SARVAM_API_KEY", KEY)
    monkeypatch.setattr(sarvam, "http", httpx.AsyncClient(transport=httpx.MockTransport(handler)))
    monkeypatch.setattr(sarvam, "USAGE_LOG", api.usage_log)
    return api


@pytest.mark.parametrize("key,expected", [("test-key", True), ("", False), (None, False)])
def test_health_says_whether_a_key_is_set(monkeypatch, fake, key, expected):
    if key is None:
        monkeypatch.delenv("SARVAM_API_KEY")
    else:
        monkeypatch.setenv("SARVAM_API_KEY", key)

    body = call("GET", "/health").json()

    assert body.keys() == {"ok", "sarvam_key", "server_time"}
    assert body["ok"] is True
    assert body["sarvam_key"] is expected
    assert body["server_time"] > 1_700_000_000
    assert fake.calls == []


def test_a_good_answer_has_the_contract_shape(fake):
    response = reroute()

    assert response.status_code == 200
    body = response.json()
    assert body.keys() == {"answers", "latency_ms"}
    assert type(body["latency_ms"]) is int
    assert body["answers"] == {
        "occupied": {"choice": "shuffle", "probabilities": {"shuffle": 0.8, "swap:smith-bench-press": 0.2}},
        "queue": {"choice": "shuffle", "probabilities": {"shuffle": 0.8, "swap:dumbbell-bench-press": 0.2}},
        "broken": {"choice": "swap:dumbbell-bench-press",
                   "probabilities": {"swap:dumbbell-bench-press": 0.8, "skip": 0.2}},
    }


def test_one_prism_request_holds_every_question(fake):
    reroute()

    [request] = fake.calls
    assert str(request.url) == "https://api.sarvam.ai/v2/systemone"
    assert request.headers["api-subscription-key"] == KEY
    assert set(request.extensions["timeout"].values()) == {5}
    sent = json.loads(request.content)
    assert sent["model"] == "sarvam-prism"
    assert sent["state"] == REQUEST["state"]
    ending = " Which change to the rest of this workout would this lifter prefer?"
    assert {name: question["instructions"] for name, question in sent["questions"].items()} == {
        "occupied": "Someone is using the station for the blocked lift and should be done in about 10 minutes." + ending,
        "queue": "There is a queue for the station, about 20 minutes." + ending,
        "broken": "The station is broken and will not be back today." + ending,
    }
    for name, question in sent["questions"].items():
        assert question.keys() == {"type", "instructions", "criteria"}
        assert question["type"] == "choice"
        assert list(question["criteria"].items()) == list(REQUEST["questions"][name].items())


def changed(edit):
    body = copy.deepcopy(REQUEST)
    edit(body)
    return body


def options(count):
    return {f"swap:{number}": "Do something else." for number in range(count)}


BAD_BODIES = {
    "one option": changed(lambda b: b["questions"].update(occupied=options(1))),
    "five options": changed(lambda b: b["questions"].update(occupied=options(5))),
    "no questions": changed(lambda b: b.update(questions={})),
    "unknown button": changed(lambda b: b["questions"].update(tired=options(2))),
    "long option id": changed(lambda b: b["questions"]["occupied"].update({"x" * 121: "text"})),
    "long option text": changed(lambda b: b["questions"]["occupied"].update(shuffle="x" * 301)),
    "extra field": changed(lambda b: b.update(extra=1)),
    "extra state field": changed(lambda b: b["state"].update(mood="tired")),
    "extra nested field": changed(lambda b: b["state"]["remaining"][0].update(kg=80)),
    "no state": changed(lambda b: b.pop("state")),
    "count sent as text": changed(lambda b: b["state"]["remaining"][0].update(sets_left="3")),
    "bool as a number": changed(lambda b: b["state"].update(minutes_left=True)),
    "number as a bool": changed(lambda b: b["state"]["recent_moves"][0].update(kept=1)),
    "51 lifts": changed(lambda b: b["state"].update(remaining=b["state"]["remaining"][:1] * 51)),
}
BAD_RAW = {
    "empty": b"",
    "empty object": b"{}",
    "not json": b"{",
    "not utf-8": b"\xff\xfe",
    "not a number": json.dumps(REQUEST).replace('"minutes_left": 42', '"minutes_left": NaN').encode(),
    "over 32 KB": json.dumps(REQUEST).encode() + b" " * 32_768,
}


def assert_error(response, status, code):
    assert response.status_code == status
    body = response.json()
    assert body.keys() == {"error"}
    assert body["error"].keys() == {"code", "message"}
    assert body["error"]["code"] == code


@pytest.mark.parametrize("body", BAD_BODIES.values(), ids=BAD_BODIES)
def test_a_bad_request_is_refused_without_calling_sarvam(fake, body):
    assert_error(reroute(body), 422, "bad_request")
    assert fake.calls == []


@pytest.mark.parametrize("raw", BAD_RAW.values(), ids=BAD_RAW)
def test_a_bad_body_is_refused_without_calling_sarvam(fake, raw):
    response = call("POST", "/sarvam/reroute", content=raw, headers={"content-type": "application/json"})

    assert_error(response, 422, "bad_request")
    assert fake.calls == []


def test_a_body_that_does_not_say_it_is_json_is_refused(fake):
    # A web page can post text/plain to localhost without a preflight, which would spend credits.
    response = call("POST", "/sarvam/reroute", content=json.dumps(REQUEST), headers={"content-type": "text/plain"})

    assert_error(response, 422, "bad_request")
    assert fake.calls == []


def test_the_content_type_may_be_written_in_any_case(fake):
    response = call("POST", "/sarvam/reroute", content=json.dumps(REQUEST),
                    headers={"content-type": "Application/JSON; charset=utf-8"})

    assert response.status_code == 200


def test_a_request_at_every_limit_is_accepted(fake):
    biggest = {f"{number}".rjust(120, "x"): "y" * 300 for number in range(4)}
    body = changed(lambda b: (
        b["state"].update(remaining=b["state"]["remaining"][:1] * 50),
        b["questions"].update(occupied=biggest),
    ))
    fake.body = prism_reply(body["questions"])
    raw = json.dumps(body).encode()

    response = call("POST", "/sarvam/reroute", content=raw + b" " * (32_768 - len(raw)),
                    headers={"content-type": "application/json"})

    assert response.status_code == 200


def test_latency_is_the_time_spent_waiting_on_sarvam(monkeypatch):
    async def slow(request):
        await asyncio.sleep(0.05)
        return httpx.Response(200, json=prism_reply())

    monkeypatch.setattr(sarvam, "http", httpx.AsyncClient(transport=httpx.MockTransport(slow)))

    assert 45 <= reroute().json()["latency_ms"] < 2000


def test_a_failure_is_logged_without_the_exception_text(fake, caplog):
    # A key with a stray newline makes httpx raise with the whole header in the message.
    fake.error = httpx.LocalProtocolError(f"Illegal header value b'{KEY}'")

    reroute()

    assert "LocalProtocolError" in caplog.text
    assert KEY not in caplog.text


def test_swift_may_leave_out_nil_values(fake):
    body = changed(lambda b: (b["state"].pop("minutes_left"), b["state"]["taken"][0].pop("free_in_minutes")))

    assert reroute(body).status_code == 200
    sent = json.loads(fake.calls[0].content)["state"]
    assert sent["minutes_left"] is None
    assert sent["taken"] == [{"station": "Smith machine", "free_in_minutes": None}]


SARVAM_SAYS = "questions.occupied.choice.criteria: secret detail from Sarvam"


def sarvam_error(code):
    return {"error": {"message": SARVAM_SAYS, "code": code, "request_id": "r1", "param": "questions.occupied"}}


@pytest.mark.parametrize(
    "sarvam_status,status,code",
    [
        (402, 402, "out_of_credits"),
        (429, 429, "rate_limited"),
        (401, 503, "no_key"),
        (403, 503, "no_key"),
        (400, 502, "bad_answer"),
        (422, 502, "bad_answer"),
        (500, 502, "bad_answer"),
        (503, 502, "bad_answer"),
    ],
)
def test_a_sarvam_error_is_mapped_and_never_retried(fake, sarvam_status, status, code):
    fake.status, fake.body = sarvam_status, sarvam_error("whatever")

    response = reroute()

    assert_error(response, status, code)
    assert SARVAM_SAYS not in response.text
    assert len(fake.calls) == 1


@pytest.mark.parametrize(
    "error,status,code",
    [
        (httpx.ReadTimeout("slow"), 504, "timeout"),
        (httpx.ConnectTimeout("slow"), 504, "timeout"),
        (httpx.ConnectError("offline"), 502, "bad_answer"),
    ],
)
def test_no_reply_is_mapped_and_never_retried(fake, error, status, code):
    fake.error = error

    assert_error(reroute(), status, code)
    assert len(fake.calls) == 1


@pytest.mark.parametrize("sarvam_status", [200, 502])
def test_a_reply_that_is_not_json_is_a_bad_answer(fake, sarvam_status):
    fake.status, fake.content = sarvam_status, b"<html>gateway</html>"

    response = reroute()

    assert_error(response, 502, "bad_answer")
    assert "gateway" not in response.text
    assert len(fake.calls) == 1


def test_a_refused_request_is_logged_with_message_and_param(fake, caplog):
    fake.status, fake.body = 422, sarvam_error("unprocessable_entity_error")

    reroute()

    assert SARVAM_SAYS in caplog.text
    assert "param=questions.occupied" in caplog.text
    assert KEY not in caplog.text


@pytest.mark.parametrize("key", ["", "   ", None])
def test_without_a_key_nothing_is_sent(monkeypatch, fake, key):
    if key is None:
        monkeypatch.delenv("SARVAM_API_KEY")
    else:
        monkeypatch.setenv("SARVAM_API_KEY", key)

    assert_error(reroute(), 503, "no_key")
    assert fake.calls == []


BAD_REPLIES = {
    "missing question": lambda answers: answers.pop("queue"),
    "unknown choice": lambda answers: answers["occupied"].update(choice="skip"),
    "missing probability": lambda answers: answers["occupied"]["probabilities"].pop("shuffle"),
    "extra probability": lambda answers: answers["occupied"]["probabilities"].update(skip=0.1),
    "probability over 1": lambda answers: answers["occupied"]["probabilities"].update(shuffle=1.2),
    "probability under 0": lambda answers: answers["occupied"]["probabilities"].update(shuffle=-0.1),
    "wrong type": lambda answers: answers.update(occupied={"type": "noul", "noul": 0.5}),
    "no choice": lambda answers: answers["occupied"].pop("choice"),
}


@pytest.mark.parametrize("break_it", BAD_REPLIES.values(), ids=BAD_REPLIES)
def test_an_answer_that_does_not_fit_the_question_is_not_passed_on(fake, break_it):
    break_it(fake.body["answers"])

    assert_error(reroute(), 502, "bad_answer")
    assert len(fake.calls) == 1


def logged(fake):
    return [json.loads(line) for line in fake.usage_log.read_text().splitlines()]


def test_every_call_adds_one_cost_line(fake):
    reroute()
    reroute()

    first, second = logged(fake)
    assert first.keys() == {"at", "route", "model", "status", "input_tokens", "output_tokens", "pages", "inr", "ms"}
    assert first["at"] > 1_700_000_000
    assert type(first["ms"]) is int
    assert {name: first[name] for name in first.keys() - {"at", "ms"}} == {
        "route": "reroute", "model": "sarvam-prism", "status": 200,
        "input_tokens": 153, "output_tokens": 0, "pages": 0, "inr": 0.000612,
    }


@pytest.mark.parametrize(
    "status,error,recorded_status",
    [(402, None, 402), (200, httpx.ReadTimeout("slow"), None)],
)
def test_a_failed_call_is_logged_too(fake, status, error, recorded_status):
    fake.status, fake.error, fake.body = status, error, sarvam_error("x")

    reroute()

    [line] = logged(fake)
    assert (line["status"], line["input_tokens"], line["inr"]) == (recorded_status, 0, 0)


@pytest.mark.parametrize("status", [200, 422])
def test_the_cost_log_holds_neither_the_key_nor_the_state(fake, status):
    if status != 200:
        fake.status, fake.body = status, sarvam_error("x")

    reroute()

    text = fake.usage_log.read_text()
    for private in (KEY, "Bench", "Smith", "shuffle", SARVAM_SAYS):
        assert private not in text


def test_nothing_is_logged_when_nothing_is_sent(monkeypatch, fake):
    monkeypatch.delenv("SARVAM_API_KEY")

    reroute()

    assert not fake.usage_log.exists()


@pytest.mark.skipif(
    not (RECORDED / "prism_reroute.json").exists(),
    reason="No real Prism reply recorded yet: run tests/real_call.py with a key.",
)
def test_the_recorded_prism_reply_passes(fake):
    fake.body = json.loads((RECORDED / "prism_reroute.json").read_text())

    response = reroute()

    assert response.status_code == 200
    for name, options in REQUEST["questions"].items():
        answer = response.json()["answers"][name]
        assert answer["choice"] in options
        assert answer["probabilities"] == fake.body["answers"][name]["probabilities"]
