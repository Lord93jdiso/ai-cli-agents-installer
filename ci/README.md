# CI

`lint.yml` is the GitHub Actions workflow for this repo (ShellCheck + smoke tests on Ubuntu,
parser check + PSScriptAnalyzer + smoke tests on Windows for both PowerShell 7 and Windows
PowerShell 5.1).

It lives here instead of `.github/workflows/` so it can be reviewed before it starts running.
To enable CI, copy it into place and commit:

```bash
mkdir -p .github/workflows
cp ci/lint.yml .github/workflows/lint.yml
git add .github/workflows/lint.yml && git commit -m "ci: enable lint workflow"
```

Then the badge in the README will go green.
