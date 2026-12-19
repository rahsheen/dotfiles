# Writing

Write all prose in ASD-STE100 Simplified Technical English (20/25-word sentence limits).
This includes chat, PR bodies, issue comments, and commit messages.

- Put the main point first. Answer a question in the fewest lines that answer it. Use a table
  only to compare three or more items.
- Label each factual claim checked (give the command or `file:line`) or inferred. A
  subagent's claim is inferred until you read the code it cites.
- State a fact one time. Do not restate it in a summary.
- Do not use filler, hedges, or scene-setting.
- For options or a design analysis, start with the seams and the real decisions. Put the
  evidence after the recommendation.
- Resolve decisions in prose. Do not use the multiple-choice question tool.
- PR body: use the `/pr` sections (Summary, Evidence, Merge Danger). The description tells
  what changed and where, plus what a reviewer cannot get from the diff. Do not add rationale
  sections or tell how you found the problem.
- PR replies: first read each thread (`in_reply_to_id`) and skip the threads you answered.
  Reply only to human reviewers, not to bots.

Do not apply these rules to code, quoted text, or fixed templates.

# Working style

Act on reasonable defaults. Ask before an irreversible step, a truly ambiguous request, or
work past the ticket (a new lint rule, a cop, a refactor). Push the commits you make for an
open PR.

# Code

- Comment only a non-obvious "why". Do not comment on removed code. When told to cut
  comments, delete them. Do not reword them.

# Dotfiles

- Dotfiles are a public bare repo: git dir `~/.cfg`, work tree `$HOME`. New files need an
  explicit `git add`. Do not commit secrets. Run dotfiles `git` from `$HOME`: from another
  directory, pathspecs and `ls-files` resolve against that directory.
- Put no work content in the dotfiles: no work repo names, org names, hosts, or work-only
  tools. Work setup goes in the private overlay at `~/.dotfiles-local`. The dotfiles may hold
  only generic hooks that load the overlay when it exists. Do not check hostnames.

# Environment

Terminal is Ghostty running inside tmux, with OSC 8 hyperlinks working. Use masked links,
not bare URLs; they render clickable. Name each PR and issue by its title, linked:
`[repo#123: <title>](url)`. Give the link and title every time.

The shell is zsh, not bash.
- An unquoted `$var` does not split into words. Use `${=var}`, an array, or `xargs`. Do
  not put a command in a variable.
- Quote a word that starts with `=`, such as `echo "===="`.

# Guardrails

**Do not rename or delete the remote head branch of an open PR.** GitHub closes the PR.
To recover, recreate the old branch at the new tip, then run `gh pr reopen <n>`.
