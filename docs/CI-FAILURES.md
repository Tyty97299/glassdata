# CI failure log (GlassData)

Every GitHub Actions failure notice is written here with what failed and how to fix it, then the email is deleted.

## 2026-12-18

### Run 50203131972 - Build, test and release - 01:40 UTC - branch release/v2.0.0
- Failed job/step: Unit tests / Run the unit tests.
- What failed: the unit test suite failed on commit 20ff8b8 (Run the AI note test on the main actor).
- How to fix: run the unit tests locally on the branch first, read the first failing test case, fix the code or the test expectation, then push again. This branch was replaced by the v2.0.1 release, so no rerun is needed.
