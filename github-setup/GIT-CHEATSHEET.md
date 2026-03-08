# Git Cheat Sheet for xNFTrek

## Daily Workflow (the 3 commands you'll use most)

```bash
# 1. Stage your changes (tell git what to include)
git add .                        # Add everything changed
git add souls/spike/SOUL.md      # Or add specific files

# 2. Commit (save a snapshot with a description)
git commit -m "what you changed"

# 3. Push (upload to GitHub)
git push
```

## See What's Going On

```bash
git status          # What files changed?
git log --oneline   # History of commits
git diff            # See exact changes before committing
```

## Undo Mistakes

```bash
git checkout -- filename    # Discard changes to a file (before committing)
git reset HEAD filename     # Unstage a file (after git add, before commit)
```

## Multiple GitHub Accounts

Since you have 2 GitHub accounts, this repo is configured to use `xnftrek` locally. Your global git config (other repos) stays untouched.

If you ever clone this repo fresh:
```bash
git clone https://github.com/xnftrek/claude-openclaw.git
cd claude-openclaw
git config user.name "xnftrek"
git config user.email "amsfajardo@gmail.com"
```

## Golden Rules

1. **Commit often** — small commits are easier to understand
2. **Write clear messages** — "fix agent comms bug" not "stuff"
3. **Pull before push** — `git pull` grabs others' changes first
4. **Never commit secrets** — API keys, passwords go in .env (gitignored)
