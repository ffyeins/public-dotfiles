# mrs

Colored status overview of every repo in `~/.mrconfig`. Replaces `mr -d ~ -m status`.

- `mrs` — the script (bash). Run through the `mrs` alias in `.zshrc`.
- Repo list: `~/.mrconfig`, a link to `.mrconfig.linux` (home server) or `.mrconfig.macos` (MacBook)
  at the root of the dotfiles.

## Output

A table with one line per repo: icon, path relative to `~`, branch and four columns. `mrs -v` adds a
block per repo below the table with its changed files, unpushed branches and stashes, the last two
with their age.

| Shown | Meaning |
| --- | --- |
| `✓` / `•` | nothing to report / something to look at |
| changed | lines in `git status --short` |
| unpushed | branch tips with commits that are on no remote |
| stashed | number of stashes |
| remote | `=` even with the upstream; `↑2` `↓4` commits ahead of / behind it, as of the last fetch; `no upstream` branch tracks nothing, or detached HEAD |

`·` is zero. Clean repos are dimmed, so that the others stand out.

## Design decisions

- **mr only provides the repo list** (`mr list`). mr has no color or theme options, and runs
  commands through a pipe unless the Perl module `IO::Pty::Easy` is installed, so git drops its colors.
- **Numbers by default, details with `-v`**, so that the overview stays at one line per repo.
- **Clean repos are shown too**, so that no output never means "all good".
- **No network access.** `↑`/`↓` can be stale; run `mr -d ~ fetch` for current numbers.
- **ANSI's normal colors only**, so the output follows the terminal theme. No bright colors and no
  hex values.
- **Colors**: yellow for changed files, green for unpushed, magenta for stashes, in the table and in
  `-v`. git's red file codes are set to yellow to match; staged files keep git's green.
  In the table, repo names are bold white and branches yellow, or both dimmed if the repo is clean.
  In `-v`, both are bold white.
- **No colors when piped** (`[[ -t 1 ]]`). git's own output gets the same choice through `$color`.
- **A repo without remotes is clean (`✓`) unless it has changes or stashes.** There is nowhere to
  push, so its unpushed number and `no upstream` are shown but don't affect the icon. With a remote,
  both are something to look at.
- The `git log` options for unpushed branches match mr's built-in `git_status`. Because of
  `--simplify-by-decoration` they list branch tips, not every unpushed commit. It also adds commits
  without a branch to connect the others; the script drops those.
- **Nothing wraps from 60 columns up**, except long file paths in `-v`: branches are cut first, then
  names. Piped output is never cut.

## Gotchas

- Don't add `-m` to `mr list`: it hides the list.
- `mr` looks for a `.mrconfig` in the current directory and its parents before `~/.mrconfig`.
  One that isn't trusted makes it fail, even with `-d ~`. That's why the script does `cd ~` first, and
  why no file in the dotfiles is named plain `.mrconfig`.
- A repo that isn't checked out only shows mr's own error on stderr, not a line in the list.
- It has to run on macOS's bash 3.2: no `mapfile`, `${array[*]-}` for arrays that can be empty, and
  braces before non-ASCII characters (`${green}✓`), or their first byte joins the variable name.
- BSD `wc -l` pads its output with spaces: use `count_lines`.
- Pad plain text, not colored text: escape codes count toward the width. Use `cell`, not `%-*s`:
  printf's widths count bytes, and `…` has three.

## Testing

The real repos are usually clean, so build throwaway ones. This makes no commits: it checks out
older history from clones instead.

```bash
demo=$(mktemp -d) && cd "$demo"
for r in clean dirty ahead behind; do
    git clone -q ~/dotfiles "$r"
    printf '[%s]\ncheckout = true\n\n' "$r" >> .mrconfig
done
echo x >> dirty/README.md; touch dirty/new.txt
git -C ahead branch -q old HEAD~2; git -C ahead branch -q -u old
git -C behind checkout -q -b feature HEAD~3; git -C behind branch -q -u origin/main

# script(1) provides a terminal, so colors stay on
script -qc "env HOME=$demo $HOME/dotfiles/scripts/mrs/mrs -v" /dev/null    # Linux
script -q /dev/null env HOME="$demo" "$HOME/dotfiles/scripts/mrs/mrs" -v   # macOS
HOME=$demo ~/dotfiles/scripts/mrs/mrs | cat -v   # piped: must have no escape codes
```

Delete the demo directory afterwards. Also run `bash -n mrs`, and `shellcheck mrs` if installed.
