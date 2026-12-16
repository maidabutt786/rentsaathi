# Team Git guide (very simple)

This project keeps **code, the dataset, `raw/` and the trained model files in the same Git
repository**. In Part 1 some rules in `.gitignore` silently skipped model files. Those rules are
now removed. Please read this once and follow it every time.

## The one rule: pull before you work, push when you finish

1. Open **GitHub Desktop**.
2. Click **Fetch origin** (top bar), then **Pull origin** if it appears.
3. Do your work.
4. In the left panel, tick every file you changed (including `.pt`, `.pth`, `.onnx`, `.pkl`,
   `.json` model files and images).
5. Write a short summary, click **Commit to main**, then **Push origin**.

Never keep model or dataset changes only on your laptop. If you do not push them, your teammate
cannot use them.

## "I added a model file but GitHub Desktop does not show it"

A file is hidden if an old `.gitignore` rule still matches it on your computer. Force-add it once
from the repository folder (PowerShell):

```powershell
git add -f ai-service/models/image_cnn.pt
git commit -m "Add trained image model weights"
git push origin main
```

The `-f` means "add it even if an ignore rule matches". After the Part 2 `.gitignore` change this
should not be needed for normal model files, but it is safe to use.

## How to check the file really arrived on GitHub

1. Open <https://github.com/maidabutt786/rentsaathi>.
2. Go to the folder (for example `ai-service/models/`).
3. The file must be listed **and** its size must not be 0 bytes.
4. Click the file, then click **Download** and confirm it opens. A file that only exists on your
   laptop is not on GitHub.

Also check that your last commit appears on the repository home page ("Commits" list).

## Do not commit secrets

Never commit `.env` files, service-account JSON files, passwords or API keys. The `.gitignore`
still ignores `.env*`, `serviceAccount*.json`, `firebase-adminsdk*.json` and similar. Only
`.env.example` files are committed.

## Git LFS (only if a single file is bigger than 90 MB)

GitHub refuses files bigger than 100 MB. Right now the largest tracked file is well under that, so
**you do not need LFS**. If a future model file is bigger than 90 MB:

```powershell
# 1. Install Git LFS once
winget install GitHub.GitLFS

# 2. Inside the repository folder
git lfs install
git lfs track "*.pt" "*.pth" "*.onnx" "*.pkl"
git add .gitattributes
git commit -m "Track model weights with Git LFS"
git push origin main
```

Then add and push the model file normally. Anyone who clones must run `git lfs install` once.
The project already documents this in `docs/TEAM_SETUP.md`.

## If you see "rejected — fetch first"

Someone pushed before you. Click **Pull origin**, fix any conflict (ask the owner if unsure), then
push again. Never force-push (`git push --force`) to `main`.
