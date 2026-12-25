# Unseeing

## Godot

- Export the game only for web browsers. Use WebAssembly.
- Use standard Godot functions and components.
- Write the game logic in GDScript. Declare all types explicitly. Set all warnings to errors.
- Do not write comments in GDScript.
- Use standard materials. If necessary, use VisualShader. Do not write shader code.
- Use only `.sculta` files for the 3D model sources in Git. Convert them to `.glb` files for Godot.
- Keep sound effects in a versioned archive on GitHub Releases. Pin the version and the SHA-256 checksum in Git.
- Get missing sounds when the Godot editor starts and before a CI build. Make sure that the SHA-256 checksum is correct before extraction.
- After the first download, use the local archive without a network connection.

## Architecture

- Assemble objects and levels from reusable components in the Godot editor without code.
- Connect objects with typed fields in the Inspector. If a necessary connection is missing, show a warning in the editor.
- Do not use names, string paths or global registries to find dependencies.
- Keep the state of each object in that object. Let the level control the lifetime of objects and simulation systems.
- Do not use global state, singletons or Autoload.
- Call game methods directly with typed arguments. Do not use signals for these calls.
- Make one event for each sound. Use the event independently for audio, visualization, echo simulation and character logic.
- Use types that prevent invalid states. Use pure functions for calculations.
- Do not use deep inheritance. Add abstractions only for existing requirements.

## Development

- If the task is clear, start immediately. If not, send questions to the user until all requirements are clear.
- Select the latest stable versions of tools and dependencies. Do not use nightly builds.
- Pin each version in the repository. Commit the lock files. Use the same versions locally and in CI.
- Keep all builds, checks and game runs free of errors and warnings, both locally and in CI. A successful exit code is not enough.
- Fix the root cause of every error and warning you find, including existing ones. Change the architecture when necessary to prevent recurrence.
- Never suppress diagnostics, weaken or disable checks, filter out messages or ignore exit codes. Run the affected checks again and verify that the output is clean.
- Do not write unit tests.
- Keep only the `Build & Run` section in `README.md`. Put each command on a new line.
- Do not maintain a wiki.
- Write other documents only if the user tells you to do this.
- Keep only development rules in `AGENTS.md`. Change them only if the user tells you to do this.

## Git

- Use trunk-based development. Make short-lived branches from `main`.
- Make branches, commit changes, push to GitHub and open pull requests (PRs) without approval.
- Change `main` only with a PR. Merge only if the user tells you to merge. Use `Rebase and merge`.
- Keep `Automatically delete head branches` enabled on GitHub. After a merge, remove the local source branch.
- Keep each commit as small as possible. Make sure that you can apply and revert it independently.
- Before each commit, build the game and start it. Make sure that the game and the changed functions operate correctly.
- Do not list Codex as a commit author or co-author.
- Write the commit subject in English. Use the imperative form. Use a maximum of 80 characters. Do not put a period at the end.
- Put a blank line before the commit body. Use a maximum of 72 characters on each line of the body.
- Do not use Git LFS for sound effects. Use Git LFS for other binary assets. Keep only the LFS pointers in Git.

## Pull requests

- Open each PR as `Ready for review`. Do not open draft PRs.
- Write the title and description in English. Use ASD-STE100 (Simplified Technical English). Keep the title short and clear.
- Give only the differences from the target branch. Use short bullet points in order of importance. Put the most important change first.
- Do not include the work steps or intermediate changes.
- For each PR update, compare the branches again. Update the title and description.
- If the PR has a browser build, put the `Play` link on the first line of the description.
- Update the link each time the PR changes.
