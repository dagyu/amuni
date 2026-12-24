# amuni

> *Amunì!* is Sicilian for "let's go!"

One command turns a new Mac into my development machine, and the same command
keeps it up to date.

```sh
curl -fsSL https://raw.githubusercontent.com/dagyu/amuni/main/init.sh | bash
```

These are my own choices, so you will probably want to [make it yours](#make-it-yours)
rather than run it as it is.

## What you get

| | |
|---|---|
| **Terminal** | [kitty](https://sw.kovidgoyal.net/kitty/), [zellij](https://zellij.dev), zsh with [oh-my-zsh](https://ohmyz.sh), autosuggestions and syntax highlighting |
| **Editor** | [Helix](https://helix-editor.com), with language servers for TypeScript, HTML, CSS and JSON |
| **Tools** | git, [bun](https://bun.sh), gh, lazygit, fzf, ripgrep, jq, [podman](https://podman.io), podman-compose |
| **Apps** | [Zen Browser](https://zen-browser.app) |
| **If you say yes** | Claude Code, Xcode and [CocoaPods](https://cocoapods.org), Flutter, Rust, Go |
| **With Claude Code** | [workflow](https://github.com/dagyu/skills-marketplace), a command and a set of skills |

kitty and zellij follow the light or dark mode of macOS. `toggle_theme` switches it.

## Usage

```sh
amuni update       # get the latest version of this repo and apply it
amuni init         # exactly the same
amuni init --ask   # also ask again about the optional tools
```

You can run these as often as you like: what is already in place is left alone.

- **Packages** are installed if missing. The ones already installed are not upgraded
  or removed: use `brew upgrade` for that. Homebrew may still upgrade libraries they
  share, such as node, when a new package needs a later version.
- **Your existing files** are moved to `~/.local/state/amuni/backups` before being
  replaced.
- **Optional tools** are asked about once. The answers are in
  `~/.config/amuni/choices`.
- **workflow** follows its own repo, so `amuni update` also gets its latest version.
  If you already have another copy of the `workflow` command, it is left alone.

### Left to do by hand

- Run `podman machine init --now` once, to create and start the virtual machine that
  runs the containers. After a restart, `podman machine start` is enough.
- Open Zen once, then run `amuni update` to apply its preferences. Install its
  extensions yourself, or sign in to Sync.
- Set your git identity with `git config --global user.name` and `user.email`.
- For Xcode, sign in to the App Store first: amuni installs it from there, with
  [mas](https://github.com/mas-cli/mas). Then open it once, to accept its license.
- For Flutter, install Android Studio.

## How it works

`init.sh` installs Homebrew if needed, clones this repo to `~/.local/share/amuni`
and runs `amuni init`.

| Path | What it holds |
|---|---|
| `init.sh` | The script behind the `curl` command |
| `bin/amuni` | The `amuni` command |
| `lib/` | The steps, with everything specific to macOS in `darwin.sh` |
| `packages/Brewfile` | What is always installed |
| `lib/optional.sh` | What is installed if you say yes |
| `lib/workflow.sh` | The workflow command and skills |
| `config/` | The configs |

**helix, zellij and kitty** configs are symlinks into the repo. Editing one edits
the repo, so commit and push it to have it everywhere. `amuni update` stops if
there are uncommitted changes, rather than losing them.

**`~/.zshrc` and `~/.gitconfig`** stay ordinary local files. amuni only keeps a
small block at the top that loads the shared version.

### Secrets

Nothing private belongs in this repo. Put API keys, your git identity and settings
for a single machine in `~/.zshrc` and `~/.gitconfig`, below the amuni block. They
stay on that machine, and override the shared settings.

## Make it yours

1. Fork the repo, and replace `dagyu/amuni` in `init.sh` and in this file.
2. Edit `packages/Brewfile` and `config/`.
3. Push, then run the `curl` command with your own address.

## Development

```sh
tests/test.sh      # uses a throwaway home folder and installs nothing
shellcheck -x init.sh bin/amuni lib/*.sh tests/*.sh
```

`gh workflow run ci` starts the full check on GitHub: it installs everything on a
clean Mac, twice, and checks that the second run changes nothing. It never starts by
itself.

The scripts must work with Bash 3.2, the version that macOS ships.

**Linux** is not supported yet. It needs a `lib/linux.sh` with the same functions as
`lib/darwin.sh`, and a way to get git in `init.sh`.

## License

[0BSD](LICENSE): do whatever you want, no attribution needed. The Helix theme is a
port of vague.nvim, under the [MIT license](NOTICE).
