# dotfiles

Shell, terminal and desktop configuration shared across four machines: a
Debian 13 desktop, WSL, an Apple Silicon Mac, and a headless box reached over
ssh.

Managed with GNU Stow as a single flat package: the repo root mirrors `$HOME`
directly, so `.zshrc` here becomes `~/.zshrc`.

## Layout

| Here | Links to | Notes |
|---|---|---|
| `.config/shell/env.sh` | `~/.config/shell/env.sh` | POSIX core sourced by bash and zsh |
| `.config/environment.d/` | same | PATH for apps started by the systemd user manager |
| `.zshrc`, `.zshenv`, `.zprofile` | same | login shell |
| `.bashrc`, `.profile` | same | kept working as a fallback |
| `.config/starship.toml` | same | one prompt for both shells |
| `.tmux.conf` | same | truecolor for named terminals only |
| `.config/alacritty/` | same | config and the generated DMS theme |
| `.config/yazi/` | same | the flavour lock, not the flavour itself |
| `.config/niri/` | same | compositor, plus the `dms/` fragments it includes |
| `.local/libexec/yazi/` | same | a chafa shim, on PATH only for yazi |
| `.local/share/fonts/` | same | Departure Mono, patched and plain, see below |
| `.local/share/applications/`, `.local/share/icons/` | same | Alacritty desktop entry and icon |
| `.gitconfig` | `~/.gitconfig` | |
| `.claude/CLAUDE.md`, `settings.json`, `statusline.sh`, `skills/` | same | Claude Code instructions, settings (plugins through `enabledPlugins`), status line and personal skills; `skills/synced` comes from the claude.ai account, the rest of `~/.claude` is credentials and local state |

`README.md` and the git files stay out of `$HOME` through
`.stow-local-ignore`, which *replaces* stow's built-in ignore list rather than
adding to it -- hence the repeated VCS entries.

## Install

    git clone git@github.com:51lv3str1/dotfiles.git ~/dotfiles
    stow -d ~/dotfiles -t ~ .

Both flags are required. Stow defaults its target to the parent of the stow
directory, which here would be `/home` rather than `$HOME`.

The repo must live at `~/dotfiles`: stow writes relative symlinks, so moving
or renaming the directory breaks every one of them. To move it, `stow -D`
first, then move, then stow again.

Stow aborts if a target already exists as a real file. Move the existing file
into the repo first -- do not copy it, or the two will drift.

Day to day: `stow -D -d ~/dotfiles -t ~ .` to unlink, and the same with `-R`
to restow after moving files around inside the repo.

## Machine-specific settings

Never commit secrets. Per-machine values go in files that are git-ignored and
sourced last:

- `~/.config/shell/local.sh` -- environment, tokens, host quirks
- `~/.config/shell/local.zsh` -- interactive zsh tweaks
- `~/.config/alacritty/local.toml` -- already the last import in
  `alacritty.toml`, so it wins over `shared.toml`; the phone uses it for a
  smaller font
- `~/.config/niri/local.kdl` -- included last by `config.kdl`, after the dms
  files and `overrides.kdl`

### Idle: blank here, lock there

DMS blanks the screen on its own, but its timeouts live in the settings file
every machine shares, so they cannot differ per host: ten minutes on mains,
three on battery.

Locking cannot work that way -- the phone must never lock itself, the laptop
must -- so it is not DMS's job here. `swayidle` does it, from each machine's
`local.kdl`:

    spawn-at-startup "swayidle" "-w" "timeout" "300" \
      "dms ipc call inhibit status | grep -qi disabled && dms ipc call lock lock"

Fifteen minutes on the workstation, five on the laptop, absent on the phone.
It comes from apt (`swayidle`), not the Brewfile: Homebrew carries no formula
for it.

The status check is what makes the shell's idle-inhibitor tile mean something
here. swayidle takes its idle signal straight from the compositor and never
sees that inhibitor, so measured with a ten-second timeout it fired with the
tile on and off alike; asking DMS first is what stops it.

### The phone's power key

`.local/libexec/phone/` holds two scripts that only the phone runs, wired up
from its `local.kdl`. They are here rather than on the phone alone so a
reinstall does not lose them; nothing else starts them.

`power-key` is bound to `XF86PowerOff`. niri would otherwise suspend on that
key, and the compositor blanks or lights the panel in about 55 ms against the
270 ms a `dms ipc call` costs on that hardware, so the script blanks through
niri first and asks the shell to lock afterwards, with the screen already
dark. It never queries the lock state -- that query alone would double the
delay, and `lock lock` is a no-op when the session is locked. The shell's own
`lockAndOutputsOff` is unused: on an already locked session it silently does
nothing, whatever the fade settings say.

The subtlety is the press that wakes the screen: niri lights the panel from
that same press and then runs the bind, so without care the screen flashes on
and dies. `touch-follow-dpms` stamps the moment the panel lights up, and the
bind waits a quarter second -- long enough for that poll to land -- before
deciding it was a deliberate press.

That watcher's real job is the touchscreen: it inhibits the digitiser through
`/sys/class/input/*/inhibited` whenever the panel is dark, the way a phone
does. Without it, niri wakes on any input, touch included, and there is no
setting to opt out.

Suspend stays off everywhere. On the phone it is not a power saving but an
outage: NetworkManager takes down the radios before sleep, so a suspended
phone is a phone with no connection. `.config/niri/local.kdl` there also takes
the power key away from niri, which would otherwise suspend on every press.

## Region and time

System state, not repo state: set once per machine.

The Debian installer splits the locale in `/etc/default/locale`: `LANG` in
`en_US.UTF-8` for program messages, the ten formatting categories in
`es_AR.UTF-8`. Keep the split. Unifying on `en_US` takes `LC_MEASUREMENT`,
`LC_PAPER` and `LC_MONETARY` back to imperial, Letter and USD.

`LC_NUMERIC` is a comma there, so `awk` prints `1234,50`. Where output has to
be parsed, `LC_ALL=C` goes in front of the script rather than in the session.

`sshd_config` carries `AcceptEnv LANG LC_*`, so over ssh the client's locale
wins over this one. Only what `locale -a` lists can be honoured; a client
forwarding anything else draws `cannot set locale`.

Timezone is separate from the locale:

    sudo timedatectl set-timezone America/Argentina/Buenos_Aires

A minimal Debian ships no NTP client, so nothing disciplines the clock:

    sudo apt install systemd-timesyncd

Enabled on install and needs no configuration -- `NTP=` is empty, so it falls
back to the Debian pool. `timedatectl` reports whether it took.

## Packages to install

Homebrew everywhere it can be, since it is the only package manager common to
every machine.

    brew install rustup
    export PATH="$(brew --prefix rustup)/bin:$PATH"
    rustup default stable
    brew bundle --file=~/dotfiles/Brewfile

rustup goes first because the Brewfile lists crates too, and `brew bundle`
installs brew's own `rust` when it finds no `cargo` on PATH. The `export` is
only for this first run; `env.sh` does it from then on.

`Brewfile` is the inventory below in machine-readable form. Keep the two in
step: `brew leaves` plus the crates below is what belongs in it, and `brew list --formula` is that
plus everything that came along as a dependency.

yazi's flavour is not versioned either: `package.toml` locks a revision and
`ya pkg install` fetches it into `flavors/`, which is git-ignored. So on a
fresh machine, once the formulae are in:

    ya pkg install

The wasm target that `wasm-bindgen` needs, and Alacritty wherever there is a
display:

    rustup target add wasm32-unknown-unknown
    cargo install alacritty

### Inventory

Use this when bringing another machine in line: install what is missing, and
drop anything installed there by another means.

| Formula | Why |
|---|---|
| `bat` | `cat` with syntax highlighting |
| `bitwarden-cli` | secrets, kept out of this repo |
| `btop` | process and resource monitor |
| `chafa` | images as terminal characters; works at 8 colours |
| `cmake` | build dependency for crates that ship C |
| `dust` | disk usage, sorted by what is actually big |
| `eza` | `ls` with icons and git state |
| `fastfetch` | system summary, run by hand |
| `fd` | friendlier `find` |
| `ffmpeg` | media conversion; yazi previews video through it |
| `fzf` | sourced by `.zshrc` for `C-r`, `C-t` and `M-c` |
| `gh` | GitHub auth and PRs |
| `glow` | markdown in the terminal |
| `go` | toolchain for the Go side of things |
| `imagemagick` | image conversion; yazi previews images through it |
| `jq` | JSON on the command line |
| `lazydocker` | docker TUI |
| `lazygit` | git TUI |
| `neovim` | editor |
| `pkgconf` | lets cargo find system libraries |
| `resvg` | SVG rasteriser yazi previews with |
| `ripgrep` | what the nvim picker greps with |
| `rustup` | keg-only; `env.sh` adds its shims to PATH |
| `starship` | the prompt |
| `stow` | installs this repo |
| `tmux` | multiplexer |
| `yazi` | file manager; `env.sh` wraps it as `y` for the cwd and for chafa |
| `zoxide` | directory jumping: `.zshrc` and `.bashrc` give `z` and `zi`, `cd` stays plain |
| `zsh-autosuggestions` | sourced by `.zshrc` |
| `zsh-syntax-highlighting` | sourced last by `.zshrc`, order matters |

Casks are macOS-only in general, but `claude-code` installs on Linux too.

From crates.io, through the `cargo` lines in the Brewfile:

| Crate | Why |
|---|---|
| `cargo-llvm-cov` | test coverage |
| `cargo-mutants` | mutation testing |
| `cargo-update` | upgrades the rest; its binaries are `cargo-install-update` and `cargo-install-update-config` |
| `wasm-bindgen-cli` | JS bindings for wasm; has to match the `wasm-bindgen` version a project locks |

`alacritty` comes from cargo too, but by hand: the headless box skips it, and
the Brewfile is shared. `brew bundle cleanup` therefore lists it as extra on
the other machines, so do not run that with `--force` there.

Upgrades go through the `update` function in `env.sh`, which runs apt, cargo
and brew in turn.

Deliberately NOT from brew:

- **zsh** -- the login shell comes from the system on every machine. Under the
  brew prefix, a broken prefix means a broken login.
- **Display and font development headers** -- these link against the platform's
  graphics stack, so brew's copies are the wrong ones on Linux.
- **niri and DankMaterialShell** -- a compositor and its shell. Not packaged by
  brew, and not on crates.io either: the `niri` crate there is an empty 0.0.0
  name reservation. See below.
- **Anything that exists on only one of the platforms.** Brew earns its keep
  by holding one inventory for all four machines; a formula that installs on
  only one of them hides that the tool is platform-specific. Those go through
  the platform's own manager.

## Linux only

    sudo apt install zsh wl-clipboard libfreetype-dev libfontconfig1-dev \
                     libxkbcommon-dev libxcb-xfixes0-dev

The last four are only needed to build Alacritty from source with cargo.

`wl-clipboard` gives `wl-copy` and `wl-paste`, which is how anything outside
the terminal reaches the system clipboard under Wayland. Wayland only: macOS
has `pbcopy`, and WSL has `clip.exe`. Whatever uses it has to pick at
runtime, so probe with `command -v` rather than assuming.

`.config/environment.d/10-path.conf` puts `~/.cargo/bin` on the PATH the
systemd user manager hands to desktop applications; without it the session
cannot launch a cargo-installed Alacritty. It applies at the next login, and
only where systemd runs the session.

Do not add the brew prefix to that file. Having it there makes `command -v
brew` succeed before `env.sh` runs, which silently skips `brew shellenv` --
and that is what exports `HOMEBREW_PREFIX` and puts brew's completions on
`fpath`.

### niri and DankMaterialShell

Installed with the installer from <https://danklinux.com/>, which adds two
OpenSUSE Build Service repositories and pulls everything from apt:

    /etc/apt/sources.list.d/home-AvengeMedia-danklinux.list
    /etc/apt/sources.list.d/home-AvengeMedia-dms.list

It brings in `niri`, `dms`, `quickshell`, `xwayland-satellite`, `matugen`,
`dgop`, `danksearch`, `dankcalendar-git`, and `greetd` with `dms-greeter`.

The greeter replaces GDM: it takes over
`/etc/systemd/system/display-manager.service` and logs straight into niri.
`/etc/X11/default-display-manager` still says `gdm3` and is simply stale --
systemd goes by the symlink. To go back:

    sudo systemctl disable greetd
    sudo ln -sf /lib/systemd/system/gdm3.service \
                /etc/systemd/system/display-manager.service

If a graphical login ever fails, Ctrl+Alt+F3 still gives a text console.

Two files in here are generated and will show up as modified whenever the
theme changes. They are tracked on purpose, so a fresh machine looks right
before DMS has run once:

- `.config/niri/dms/colors.kdl`
- `.config/alacritty/dank-theme.toml`

DMS 2.x keeps its config in `~/.config/dms` and leaves
`~/.config/DankMaterialShell` as a symlink to it, so only `settings.json` in
there links into this repo. stow does not own that directory symlink and
refuses the whole package while it exists: a restow needs it out of the way.

## macOS

Alacritty is installed from cargo there too, with the `.app` bundle built by
hand, since `cargo install` only drops a bare binary. Same version as every
other machine.

The brew prefix is `/opt/homebrew` on Apple Silicon. Nothing here hardcodes
it: `env.sh` probes the three known prefixes at runtime.

`environment.d` is systemd, so it is inert there, as are the `.desktop` entry,
the icon, and everything under `.config/niri`. They link harmlessly and are
ignored.

### The fonts need a symlink, not stow

fontconfig is not used by native macOS applications; they read
`~/Library/Fonts`. This repo targets `~/.local/share/fonts`, which is the
Linux path, so link both files directly instead:

    ln -s ~/dotfiles/.local/share/fonts/DepartureMonoNerdFont-Regular.otf \
          ~/Library/Fonts/

The patched face is the one that matters here: the fontconfig rule that
supplies the Nerd Font icons on Linux does nothing under Core Text, so a font
that carries its own icons is what keeps the prompt from turning into boxes.

`brew install --cask font-departure-mono` also works, but pins a version
independent of this repo, so the terminal can end up looking different from
the other machines.

## Headless box

From a fresh Debian with nothing but git and brew:

    git clone git@github.com:51lv3str1/dotfiles.git ~/dotfiles
    brew install rustup
    export PATH="$(brew --prefix rustup)/bin:$PATH"
    rustup default stable
    brew bundle --file=~/dotfiles/Brewfile
    stow -d ~/dotfiles -t ~ .
    sudo apt install zsh
    chsh -s /usr/bin/zsh

Bundle before stow: stow itself comes out of the Brewfile. zsh comes from apt
rather than brew, for the reason under Inventory.

Skip `cargo install alacritty` here, and the `-dev` packages that go with it:
there is no display to draw on. The crates in the Brewfile still apply.

There is no desktop, but there is a monitor, so the VTs are what gets used.
kmscon owns them: it replaces the kernel console with its own terminal
emulator, drawing TrueType fonts and reporting `TERM=xterm-256color`.

    sudo apt install -t trixie-backports kmscon

Backports because trixie itself carries none. It ships `kmsconvt@.service`,
which leaves `getty@.service` disabled -- re-enable that one to go back.

That is why nothing here special-cases `TERM=linux` any more -- the palette
repaint, tmux's 16-colour theme and the prompt rule that banned anything a
bare tty cannot draw all existed for a console that no longer appears.

Its font goes in `/etc/kmscon/kmscon.conf`, as `font-engine=pango` with
`font-name=DepartureMono Nerd Font` -- the patched face, which carries the
icons itself, so root needs no fallback rule to draw them. But kmscon runs as
root, and root reads neither `~/.local/share/fonts` nor `~/.config/fontconfig`,
so the font has to be reachable from outside `$HOME`:

    sudo mkdir -p /usr/local/share/fonts/kmscon
    sudo ln -sfn ~/dotfiles/.local/share/fonts/DepartureMonoNerdFont-Regular.otf \
                 /usr/local/share/fonts/kmscon/
    sudo fc-cache -f

Links and not copies, or the console drifts from the font in here. Check what
root resolves before blaming kmscon:

    sudo fc-match "DepartureMono Nerd Font"

kmscon resolves the face once at startup, so `systemctl restart kmsconvt@tty1`
is what makes a change take -- and that logs out whatever is on that VT.

`font-size` is in points, so at 96 DPI it wants a value whose pixel height
comes out whole: 18 gives 24 px, 24 gives 32 px. A fractional height leaves
`█` short of its cell and every box-drawing banner picks up hairlines
between the rows. Alacritty hides this -- `font.builtin_box_drawing` draws
those glyphs itself instead of asking the font -- so the console is the only
place the size matters.

The flat layout is all or nothing, so the font, the desktop entry and the niri
config land there too. They are inert without a display, which is cheaper than
maintaining a second layout.

`.zshenv` matters most there: `ssh host 'command'` starts a shell that is
neither interactive nor login and reads nothing else, so without it a remote
command gets a bare PATH.

Bash has no equivalent. Its only hook there is `$BASH_ENV`, which has to be in
the environment already, and sshd exports none of the user's unless the server
sets `PermitUserEnvironment yes`. `env.sh` exports it anyway, which covers
scripts, make and git hooks started from a configured session. But where bash
is the login shell, `ssh host 'command'` still needs `bash -lc` around the
command, or that sshd setting.

## Departure Mono

The repo's only binary.
[Departure Mono](https://departuremono.com/) by Helena Zhang, under the
SIL Open Font License 1.1 (`.local/share/fonts/LICENSE-DepartureMono.txt`),
which permits redistribution.

It is vendored rather than installed per-machine so every terminal renders
identically, and because `alacritty.toml` naming a missing font fails silently
into the system monospace.

Under fractional scaling, bitmap console fonts -- Terminus, the IBM VGA 8x16
clones -- get resampled into mush. Departure Mono is an outline pixel font and
survives it.

### Nerd Font icons

Departure Mono ships no Nerd Font icons, hence the two ways of getting them.

The terminal uses `DepartureMono Nerd Font`, the upstream patched build, which
carries them in the same face. Powerline separators need that: borrowed from
the Mono symbols font they get squeezed into one cell and the prompt's segments
come apart at every seam.

Everywhere else the plain face is enough, and
`.config/fontconfig/conf.d/10-nerd-font-symbols.conf` prefers `Symbols Nerd
Font Mono` for it and for generic `monospace`. Only the icons come from there:
fontconfig weighs glyph coverage, so text keeps resolving to the real font.

    fc-match "Departure Mono"                # Departure Mono
    fc-match "Departure Mono:charset=e0b0"   # Symbols Nerd Font Mono
    fc-match "monospace"                     # Noto Sans Mono
    fc-match "monospace:charset=e0b0"        # Symbols Nerd Font Mono

This is the fontconfig side of it, so it covers Linux only: native macOS
applications go through Core Text and ignore the file.
