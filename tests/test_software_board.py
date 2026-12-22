"""Run: python3 -m unittest tests/test_software_board.py"""
import sys
import unittest
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools" / "software-board"))
import board  # noqa: E402

NOW = datetime(2026, 12, 22, tzinfo=timezone.utc)
ROADMAP = """# Roadmap
## NOW — Sprint
- [ ] Håkan's manual test: rename a recording
- [x] Already shipped
- [ ] Fix the export
| Item | Status | Notes |
| ---- | ------ | ----- |
| Engine v2 | ✅ Reviewed, waiting for Håkan to try | ADR-004 |
| Phone app | ✅ Live 2026-11-25 | url |
| Hydration bug | ⏳ Not started | SSR |
## NEXT
- **Undo**: Ctrl+Z to undo moves. More text
  continued here
## LATER
- An idea
## Done
- Not an idea
"""


def pr(title, n=1, login="someone", created="2026-12-01T00:00:00Z", merged=None, draft=False):
    return {"title": title, "number": n, "user": {"login": login}, "created_at": created,
            "merged_at": merged, "draft": draft, "html_url": f"https://github.com/o/r/pull/{n}"}


class Lanes(unittest.TestCase):
    def setUp(self):
        self.b = board.build(ROADMAP, [
            pr("feat(x): newer", 2, created="2026-12-10T00:00:00Z", draft=True),
            pr("docs: older", 3),
            pr("chore(deps): bump y", 4, "dependabot[bot]", "2026-10-01T00:00:00Z"),
            pr("fix: resolve npm audit vulnerabilities", 5),
        ], [
            pr("feat: shipped", 6, merged="2026-12-20T00:00:00Z"),
            pr("fix(deps): patch", 7, merged="2026-12-21T00:00:00Z"),
            pr("docs: handoff", 8, merged="2026-12-19T00:00:00Z"),
            pr("feat: long ago", 9, merged="2026-10-01T00:00:00Z"),
            pr("feat: rejected", 10),
        ], [{"name": "claude/x", "message": "wip", "date": "2026-11-22T00:00:00Z"}], NOW)

    def titles(self, lane):
        return [c["title"] for c in self.b["lanes"][lane]]

    def test_roadmap_items_land_in_their_lanes(self):
        self.assertEqual(self.titles("idea"), ["An idea"])
        self.assertEqual(self.titles("test"), ["Rename a recording", "Engine v2: ADR-004"])
        self.assertEqual(self.titles("now"), ["Fix the export", "Hydration bug: SSR", "claude/x"])

    def test_continuation_lines_are_kept_in_the_full_text(self):
        card = self.b["lanes"]["next"][0]
        self.assertEqual(card["title"], "Undo: Ctrl+Z to undo moves")
        self.assertTrue(card["full"].endswith("continued here"))

    def test_open_prs_are_oldest_first_without_dependency_updates(self):
        self.assertEqual(self.titles("pr"), ["Older", "Newer"])
        self.assertEqual([c["chip"] for c in self.b["lanes"]["pr"]], ["ready", "draft"])
        self.assertEqual(self.b["deps"], {"count": 2, "oldest": "2026-10-01T00:00:00Z"})

    def test_done_is_recent_merged_features_and_fixes_only(self):
        self.assertEqual(self.titles("done"), ["Already shipped", "Phone app: url", "Shipped"])
        self.assertEqual(self.b["lastMerge"], "2026-12-21T00:00:00Z")

    def test_missing_roadmap_is_reported_not_hidden(self):
        self.assertFalse(board.build(None, [], [], [], NOW)["roadmap"])


class Failure(unittest.TestCase):
    def test_unreadable_repo_becomes_an_error_not_an_empty_board(self):
        def fail(*a, **k):
            raise board.ApiError("HTTP 403")
        original, board.api = board.api, fail
        self.addCleanup(setattr, board, "api", original)
        self.assertEqual(board.project("o", "r", "R", NOW), {"id": "r", "name": "R", "error": True})


if __name__ == "__main__":
    unittest.main()
