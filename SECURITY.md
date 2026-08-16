# Security Policy

## What this project does

The installer downloads and runs **third-party install scripts and packages** (npm packages and
`curl ... | bash` / `irm ... | iex` installers published by each agent's vendor). Read the scripts
before running them if you are on a machine where that matters.

Only official vendor domains and repositories are used. If you spot an entry pointing somewhere
suspicious (typosquatted npm package, unofficial mirror), please report it — that is the most
likely security issue in this repo.

## Reporting a vulnerability

Open a [GitHub issue](https://github.com/Lord93jdiso/ai-cli-agents-installer/issues) for
non-sensitive problems, or use GitHub's **Report a vulnerability** (Security → Advisories) for
anything sensitive. Please include the affected script, OS and shell version, and steps to
reproduce.
