# Contributing

How Felterra: Cardboard Brigade is released. For how the code is written and tested, see
[`AGENTS.md`](AGENTS.md).

## Versioning

Versions are `MAJOR.MINOR.PATCH`, tagged `v0.0.1`. While the game is a prototype every release bumps
**patch**, and nothing is promised between versions: settings and records may be lost.

## Releasing

1. Set `config/version` in `project.godot`, in a pull request of its own (`chore/version-0-0-1`).
   The release checks the tag against it.
2. Once it's merged, tag `main` with an annotated, signed tag, and push it:

   ```sh
   git checkout main && git pull
   git tag -s v0.0.1 -m "Felterra: Cardboard Brigade 0.0.1"
   git push origin v0.0.1
   ```

3. The **Release** workflow tests the game and exports it for each system with `tools/export.sh`.
   Once every build is there, it attaches them and their checksums to a **draft** release. If it
   fails, there's no draft: run the failed job again.
4. Read the draft. Trim the generated notes to what players would notice, then **publish it by
   hand**.
5. Publishing it posts it in #updates on Itrium's Discord and notifies the Playtester role. That
   needs the repository secret `DISCORD_RELEASES_WEBHOOK`. Run **Announce release** by hand to post
   an earlier release.
6. Publishing it also pushes the same builds to the game's
   [itch.io page](https://itrium.itch.io/felterra-cardboard-brigade), checked against the release's
   checksums first, one channel for each system. That needs the repository variable `ITCH_GAME` (the
   page as `user/game`) and the secret `BUTLER_API_KEY`; without the variable it does nothing. Run
   **Publish to itch.io** by hand to push an earlier release. If a push fails partway, some systems
   have the new version and some don't: run it again with the same tag.

To see a release's builds without making one, run the **Release** workflow by hand, or
`tools/export.sh` on a Mac with Godot's export templates installed. Linux can export all but the
macOS build: `tools/export.sh build/release windows linux linux_arm`.

The builds aren't signed by Apple or Microsoft, so both systems warn before opening them the first
time.
