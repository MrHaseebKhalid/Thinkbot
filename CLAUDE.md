# Working in this repo

## Commits and credit

Haseeb Khalid (MrHaseebKhalid) directs the work and Claude writes code with him. The history should show that accurately.

- Author every commit with the configured git identity (Haseeb). Don't switch the author to Claude, and don't alternate authors.
- End every commit that Claude wrote or helped write with a `Co-Authored-By: Claude <model> <noreply@anthropic.com>` line. Leave it off commits Haseeb wrote alone.
- Make one complete, working change per commit. Don't split or pad work to raise the commit count, and don't bundle unrelated features.
- Use Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `chore:`, `ci:`, `build:`) with a subject under 72 characters.
- Work on a branch, open a pull request, and merge only when the checks pass.
- Never commit API keys, passwords, keystores or `.env` files.
- Don't rewrite history that is already on `main`.
