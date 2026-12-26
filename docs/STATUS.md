# Status

**Now:** M0 passed on 26 December. Prism answered 11 real calls: median 97 ms, slowest 320 ms, 431 tokens each, Rs 0.019 in total, the same choice every time and also with the options in another order.

| Brief | State |
|---|---|
| M0-A app shell | merged |
| M0-B server | merged, with a real recorded Prism reply in the tests |
| M1-E the look, part 1 | ready to start, on Opus |
| M1-C reroute engine | ready once M0 passes |
| M1-D plates, targets, picks, tub maths | ready once M0 passes |
| M1-E the look, part 2 | waits for the pick |
| M1-F logger | waits for C, D and part 2 of E |
| M1-G server fixes, tagging and Document AI trial | waits for the key and two tub photos |

**Placeholder data:** the split, the gym stations and the exercise tags in `/data`. The screens in the app shell.

**Missing:** `reference/engine.js`, my split, my gym's stations, two tub photos.

**Not tested:** iOS 18, since no iOS 18 simulator is installed. Any real phone.
