# Rule Explorer

On desktop choose **Simulation → Rule Explorer** or use the Automaton sidebar. On iPhone and iPad tap **Rule Explorer** below the model picker. The lab runs a separate 48 × 48 board with wrapping edges. Opening the lab pauses normal playback. The original board stays intact.

## Try a collision

Choose **Collision**, select **Repeat** (Exact repeat on desktop), then Run. Two gliders leave a block. Generation 23 matches generation 22. Drag History back to 21, then Step. There are four live cells in both generations 21 and 22, but the arrangement changes.

**Population** stops after five consecutive steps without a change in the number of nonzero cells. Try Glider to see why this does not imply a still life. **Repeat** compares every cell, including fading states, with the previous 256 boards at most. It detects period 1 and longer loops at the same coordinates. It does not compensate for motion. Blinker repeats after two steps.

History keeps the current board and up to 256 earlier boards. Stepping from an earlier point replaces the later history. Restart returns to the starting board, including an imported pattern.

## Choose a rule

**Birth / Survival** uses the eight surrounding cells. Apply starts a fresh board. In B3/S23, three neighbors cause birth and two or three allow survival. B36/S23 is HighLife. B2/S/C3 is Brian’s Brain. Generations also accepts survival/birth/states, for example 23/3/4. Only state 1 counts as a live neighbor. A dying cell progresses through the remaining states before returning to zero.

For generated rules, choose a Moore square or von Neumann diamond, radius 1–3 and 2–8 states. The center is included. The five modes use different information to choose the next state.

| Mode | What matters |
| --- | --- |
| Anisotropic | The arrangement and orientation of cells |
| Isotropic | The arrangement, treating rotations and reflections alike |
| Totalistic | The sum of state values |
| Shell-totalistic | Separate sums for each squared distance from the center |
| State-totalistic | The number of cells in each state |

Activation controls how often a neighborhood is assigned a nonzero output. Density controls the starting board. Keep empty neighborhoods empty prevents spontaneous births in empty space. A new seed changes the generated mapping and starting board. In Birth / Survival mode it changes only the starting board.

## Exchange experiments

- A TG1 code or JSON recreates the rule and its seeded start. The code uses URL-safe Base64. It is specific to TesseraGrid.
- Copy RLE to preserve the board at the selected generation. Import starts a new history at generation zero. Smaller patterns are centered. Keep the TG1 comment for generated rules. Other tools may not understand these rules.
- Paste a code, JSON, rule string or RLE text into Import. Use a single pattern up to 48 × 48 with a terminating exclamation point. Input is limited to 32 KiB. Export before leaving the app if you want to keep a discovery.

## Credits

[u/cenysor’s Cells](https://cenysor.neocities.org/programming/cells/) inspired the rule generation controls. **u/minh_27_ten** suggested combining rule strings and automatic stops with history and RLE for collision analysis. TesseraGrid implements its own rules and exchange format.

## Development checks

Run `bash Tests/check.sh` for the host bridge and engine tests and `bash Tests/ui.sh SIMULATOR_UDID` on a disposable simulator. The Explorer UI test checks automatic stopping for all three sample patterns and confirms the original generation survives closing the sheet. The December 15, 2026 local Cargo audit reported no known vulnerabilities in the Apple lockfile.

## Reference parity candidate

The iPhone/iPad engine follows TesseraGrid desktop's exact and motion-aware 256-generation repeat semantics, including full multistate equality and signed wrap displacement. The local bookmark shelf preserves exact selected RLE, generation, and embedded TG1 rule; restore starts a new history at generation zero. No network is involved. The Watch's native binary engine offers a bounded four-generation repeat detector with shifts up to one cell per axis; it does not claim full desktop Rule Explorer parity.
