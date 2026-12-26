# Status

**Now:** M0 passed on 26 December. Prism answered 11 real calls: median 97 ms, slowest 320 ms, 431 tokens each, Rs 0.019 in total, the same choice every time and also with the options in another order.

| Brief | State |
|---|---|
| M0-A app shell | merged |
| M0-B server | merged, with a real recorded Prism reply in the tests |
| M1-E the look, two directions | done. Kept whole on the branch `ui-backup` |
| UI-2 machine, made quiet | ready, on Opus. Branch `ui` |
| M1-C reroute engine | ready. Branch `engine` |
| M1-D plates, targets, picks, tub maths | ready. Branch `kit` |
| M1-F logger | waits for C, D and UI-2 |
| M1-G server fixes, tagging and Document AI trial | waits for a free slot. The Document AI trial also needs two tub photos |

**Placeholder data:** the split, the gym stations and the exercise tags in `/data`. The screens in the app shell.

**Missing:** `reference/engine.js`, my split, my gym's stations, two tub photos.

**Not tested:** iOS 18, since no iOS 18 simulator is installed. Any real phone.
