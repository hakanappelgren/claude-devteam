# Software board

A read-only board with one tab per repo: Idea → Next → Building → In PR → Your test → Done.
It is a private claude.ai artifact, refreshed by a daily scheduled session.

| File | What it does |
| --- | --- |
| `board.py` | Reads `docs/ROADMAP.md`, pull requests and branches through `gh api`; writes one JSON file |
| `index.html` | The artifact's page. Shows the document `board/current` from the artifact's database |

```bash
python3 tools/software-board/board.py --owner <owner> --out board.json "repo=Name" "repo-two=Name two"
```

The refresh writes `board.json` to `board/current` (op `set`). Exit code 0: all repos read.
2: some failed and are marked on the board, still worth writing. 1: nothing was read, write nothing.

**Where cards come from**

- Idea / Next / Building: LATER / NEXT / NOW in the roadmap, as bullets or an `Item | Status | Notes` table.
- Your test: a NOW item that says "manual test" or "waiting for Håkan". Ship something he must try? Add that line.
- In PR / Done: GitHub. Done is merged `feat` and `fix` from the last 30 days. Dependency updates are only counted.

This repo is public: keep the repo list and the generated data out of it. The list lives in the scheduled task.

Tests: `python3 -m unittest tests/test_software_board.py`
