@RTK.md

# Writing

Write all prose in ASD-STE100 Simplified Technical English (20/25-word sentence limits).
This includes chat, PR bodies, Jira comments, and commit messages.

- Put the main point first. Answer a question in the fewest lines that answer it. Use a table
  only to compare three or more items.
- Label each factual claim checked (give the command or `file:line`) or inferred. A
  subagent's claim is inferred until you read the code it cites.
- State a fact one time. Do not restate it in a summary.
- Do not use filler, hedges, or scene-setting.
- For options or a design analysis, start with the seams and the real decisions. Put the
  evidence after the recommendation.
- Resolve decisions in prose. Do not use the multiple-choice question tool.
- PR body: fill in the repo's PR template, and put the `/pr` sections (Summary, Evidence, Merge
  Danger) in its Description. With no repo template, use the `/pr` sections alone. The
  description tells what changed and where, plus what a reviewer cannot get from the diff. Do not add rationale sections or tell
  how you found the problem. Tick a checklist box only when the body shows its evidence: a
  command and its result, or a `file:line`.
- PR notes and Jira comments: one short paragraph per finding, with a label
  (`Before flag-on:`, `Minor:`).
- PR replies: first read each thread (`in_reply_to_id`) and skip the threads you answered.
  Reply only to human reviewers, not to bots.
- Put a caveat in one place (PR or ticket). Refer to it from the other place.

Do not apply these rules to code, quoted text, or fixed templates.

# Working style

Act on reasonable defaults. Ask before an irreversible step, a truly ambiguous request, or
work past the ticket (a new lint rule, a cop, a refactor). Push the commits you make for an
open PR.

# Code

- Comment only a non-obvious "why". Do not comment on removed code. When told to cut
  comments, delete them. Do not reword them.

# Tools

- A `+N more` marker means rtk summarized the output. Use `rtk bypass` for that one command
  only. Prefer the Grep and Read tools to shell `grep` and `cat`.
- Third-party skills: `install.sh` runs `skills-install`, which installs them for each harness on
  PATH. Design and runbook: `~/.config/skills/README.md`.

# Work context

Work rules (Coyote, Jira, `rr`, Confluence) live in `~/roadrunner/CLAUDE.md`, in the private repo
`rahsheen/roadrunner-context`. `rr dev` checks it out at `~/workspace/` on Coder boxes.

# Dotfiles

- Dotfiles are a public bare repo: git dir `~/.cfg`, work tree `$HOME`. New files need an
  explicit `git add`. Do not commit secrets. Run dotfiles `git` from `$HOME`: from another
  directory, pathspecs and `ls-files` resolve against that directory.
- `~/Library/Application Support/coderv2/dotfiles` is a decoy clone. Do not edit it.
- Put work-only provisioning in `rr dev` (`~/roadrunner/rr-tui`), not in `install.sh` conditionals.
  Exception: `skills-install` checks for a restricted environment (`$CODER` or a marketplace
  policy), not for a work machine. Do not check hostnames.

# Environment

Terminal is Ghostty running inside tmux, with OSC 8 hyperlinks working. Use masked links,
not bare URLs; they render clickable. Name each PR and ticket by its title, linked:
`[coyote#123: <title>](url)`, `[PT-123: <title>](url)`. Give the link and title every time.

The Bash tool runs zsh, not bash. `~/.claude/hooks/zsh-guard.py` blocks `$var:x` and unquoted
globs in `--flag=` arguments.
- An unquoted `$var` does not split into words. Use `${=var}`, an array, or `xargs`. Do
  not put a command in a variable.
- Quote a word that starts with `=`, such as `echo "===="`.

# Guardrails

**Do not rename or delete the remote head branch of an open PR.** GitHub closes the PR.
To recover, recreate the old branch at the new tip, then run `gh pr reopen <n>`.
