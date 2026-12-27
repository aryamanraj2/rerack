# Status

**Now:** the reroute engine and the lifting maths are merged, with 143 tests. The owner is refining the UI live with its builder. Changes to how the app works come after that, so the logger and everything later wait for them.

M0 passed on 26 December. Prism answered 11 real calls: median 97 ms, slowest 320 ms, 431 tokens each, Rs 0.019 in total, the same choice every time and also with the options in another order.

| Brief | State |
|---|---|
| M0-A app shell | merged |
| M0-B server | merged, with a real recorded Prism reply in the tests |
| M1-E the look, two directions | done. Kept whole on the branch `ui-backup` |
| UI | in progress. The owner directs the builder live, so `briefs/UI-2-refine.md` is background only. Branch `ui` |
| M1-C reroute engine | merged. Not connected to the app or to Prism yet |
| M1-D plates, targets, picks, tub maths | merged. Not connected to the app yet |
| M1-F logger | waits for the UI and the owner's changes |
| M1-G server fixes, tagging and Document AI trial | ready. The Document AI trial still needs two tub photos |

**Placeholder data:** the split, the gym stations and the exercise tags in `/data`. The screens in the app shell.

**Missing:** `reference/engine.js`, my split, my gym's stations, two tub photos.

**Not tested:** iOS 18, since no iOS 18 simulator is installed. Any real phone.

**Known limits of the engine:**

- The time limit sometimes cuts a lift that would have fitted after reordering.
- "Never done before." also appears for lifts done without a weight, such as push-ups.
- "On time" counts waits that were known before the tap, so a move can mean standing around and still finish on time. The sentence says how long you stand.
