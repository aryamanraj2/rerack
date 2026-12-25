# M1-G: exercise tagging and the Document AI trial

**Do not start until** M0-B is merged, `/health` says `sarvam_key: true`, and two tub photos are in `reference/tubs/` in the main repo folder. If only the photos are missing, do part 1 and say so.

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-g`
**Simulator:** none.

## Goal

Two answers we need early, from the real API. First, does Sarvam 105B tag exercises well enough to trust? Second, can Document AI read a curved, shiny protein tub? Nobody has tried the second one yet, and a whole pillar of the app stands on it, so an honest "badly" today is worth a lot.

## You may touch

- `server/rerack/`, `server/tests/`
- `scripts/tag_exercises.py`, `scripts/try_tub.py`
- `data/exercises.json`, only through the script
- `docs/trials/` (new)

## Read before writing any Sarvam code

Fetch with `curl -sSL`: 

- https://docs.sarvam.ai/api-reference/chat/chat-completions.md
- https://docs.sarvam.ai/api/token-factory/models/sarvam-105b.md
- https://docs.sarvam.ai/doc-ai/extract/overview.md
- https://docs.sarvam.ai/doc-ai/extract/schema-design.md
- https://docs.sarvam.ai/doc-ai/extract/configuration.md
- https://docs.sarvam.ai/doc-ai/extract/response-format.md

What the orchestrator already confirmed on Dec 25:

- 105B: `POST /v1/chat/completions` still works, is called legacy now, and has a `/v2` twin. Use `/v1`. Reasoning is **on by default** and eats `max_tokens` (default 2,048 on `/v1`), so turn it off with `reasoning_effort` null for tagging and check that you get full JSON. `response_format` takes `json_schema` with `name`, `schema` and `strict: true`. Rs 10 in and Rs 25 out per 1M tokens.
- Extract: `POST /doc-ai/v1/job/extract`, multipart, with `schema` as a JSON **string**, then `GET /doc-ai/v1/job/{id}/status`, then `/results`. Final states are `completed`, `partially_completed`, `failed` and `rejected`. Rs 1 a page in `basic` mode, Rs 2.50 in `advanced`. A field that is not found is null with confidence 0.
- Some sources have `region_norm` in place of `bbox_norm`.

**Budget for this whole brief: Rs 30.** The balance may be only Rs 100. Print a running total from `usage.jsonl` and stop at the limit. Stop at once on a 402.

## Skills

| Stage | Use | Take from it |
|---|---|---|
| The tag route and both scripts' logic | `superpowers:test-driven-development` | recorded answers first, real calls last. Tests cost nothing and calls do |
| A wrong or odd answer from the API | `superpowers:systematic-debugging` | change one thing at a time and write down what it did. This is an experiment |
| Code is complete | `ponytail:ponytail-review` | trial scripts stay short |
| Both trial documents | `humanizer:humanizer` | plain writing without filler. Keep every number exact |

**This brief wins over the skills on:** nothing may make a real call only to satisfy a test step. The budget comes first. If a skill about the Claude API, Bedrock or document AI on AWS offers itself, skip it. This is Sarvam.

## Part 0: three small server fixes

Found in review after the server was merged. Test first, each on its own.

1. When Sarvam answers 200 and the SDK cannot parse the reply, the cost line says 0 tokens and Rs 0, though the call was billed. Log the tokens from the raw reply when they are there, and the real status.
2. An answer whose `choice` is not the option with the highest probability passes today. Make it a `bad_answer`. Ties are fine.
3. `scripts/run_server.sh` hides a `.env` line that cannot be parsed, on purpose, so the key is never printed. When `.env` exists but `SARVAM_API_KEY` ends up empty, print one line that says so, without the content.

## Part 1: tagging

**The route.** `POST /sarvam/tag`, as in the contract, using the client, error mapping and cost log in `sarvam.py`.

- The JSON schema's enums come from `data/enums.json`, never typed again by hand.
- The system message is short: what each field means, that `stations` lists everything needed at the same time, that dumbbell work on a bench needs both, that a barbell bench press needs only `bench`, and that `same_as` is only for the same lift under another name, not a similar lift.
- Check the result even though it is strict: every enum valid, `same_as` null or one of the ids that were sent, no doubled stations. On a bad result try once more, then 502 `bad_answer`.
- Name up to 80 characters, `closest` up to 8.

**The list.** `scripts/tag_exercises.py` picks 150 common strength lifts from free-exercise-db (https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json, public domain, **no images**) and tags them.

- Choose them by rule, not by a model: `category` strength or powerlifting, no stretching, no bands, balls or foam rolls. Then make sure all 56 lifts in today's `data/exercises.json` are there under the same ids, because the seed split uses those ids. Give common gym names: "Bench Press", not "Barbell Bench Press - Medium Grip".
- Cache each raw answer in `server/tests/recorded/tags/`, so running it again costs nothing. At most 4 calls at once.
- Before writing the file, compare the 56 hand-tagged ones with the model's tags, field by field.
- Write `docs/trials/tagging.md`: how many of the 56 match for each field, a table of every difference with your view of who is right, and the full list as one compact table (name, muscle, pattern, stations, load), so the owner can skim it in five minutes.
- Write the result to `data/exercises.json` in the same shape and format as now. Where the model is clearly wrong, keep the hand tag and mark it in the table. All tests in `Packages/SessionCore` must still pass.

**Live check.** Send these through the route: "Incline Smith Press", "Chest supported row", "Pec dec", "JM press", "Dumbbell curl but on incline", "Hack squat machine", "Landmine press", "asdfgh". For each, send the closest five names from our list by simple word overlap. Report the answers and the time each took.

## Part 2: Document AI

`scripts/try_tub.py <image...>` sends each photo to Extract with this schema and saves the raw result in `docs/trials/`:

- `product` string, `net_grams` number, `serving_grams` number, `protein_grams` number (per serving, not per 100 g), `servings` number, `ingredients` string exactly as printed, `amino_amounts_listed` boolean (true only if grams for single amino acids are printed).
- Write each description carefully, following the schema design page. Indian labels often have a per 100 g column next to the per serving column, and mixing them up is the most likely mistake.
- Nulls instead of guesses.

Then:

1. Run both photos in `basic` mode with `language` `en-IN`. Read the labels yourself from the photos and compare every field.
2. If a field is wrong or missing, change **one** thing at a time and say what it did: a clearer description, `auto_orient`, a crop to the nutrition table, `advanced` mode. At most 10 pages in total.
3. Draw every returned box on the photo with Pillow, run through `uv run --with pillow`, not added as a dependency, and save it. Say whether the boxes sit on the right text, and whether `bbox_norm` or `region_norm` came back.
4. Measure the time from submit to result for every run.
5. Do the photos have EXIF rotation? Say what happens to the boxes when they do. The app will need to know.

Write `docs/trials/tub.md`: a table with field, real value, read value, confidence and right or wrong; the times; the boxed images; and a plain verdict: use it as is, use it with a crop step, or it does not work. Say whether the 0.8 confidence line separates the right values from the wrong ones. If it does not, say which number would.

Do not build the `/sarvam/tub` route yet. The trial decides its shape. Do not put the owner's photos in git. Save boxed images in `shots/` and only describe them in the document.

## Acceptance checks

1. `cd server && uv run pytest -q` passes with no network and no key, including the tag route with a recorded answer, a bad enum, a `same_as` that was not sent, a retry that works, 402, and broken JSON.
2. `swift test` in `Packages/SessionCore` passes with the new list.
3. Both trial documents are written, and the total spend in rupees is in the report.

## Out of scope

`/sarvam/note`, `/sarvam/tub`, app code, Clef, swap suggestions from a model.
