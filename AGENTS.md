# Repository workflow

- Base new work on `develop` and use a task branch for each change.
- Integrate task branches into `develop`. Merge into `main` only when the user explicitly requests it.
- Write commit and merge messages in English using the Angular format: `type(scope): imperative summary`.
- Push the current branch to `origin` immediately after each commit. Set the upstream on the first push.
