# Janina

`cmmss/run` creates a locked, hidden `janina` account, installs T3 via the
official installer (`https://t3.codes/install.sh`), and starts it on port 3773
at boot through `t3 __service-launcher` so in-app updates work. Janina uses
Homebrew Bash.

Setup runs `base` and `janina` as Janina with `SKIP_BREW=1`, using root-owned
copies beside the launcher. `janina` shares Git and OpenCode settings with slop.
Setup skips package installation and leaves repository placement and `~/src` to
you. No kilobase or FVM setup runs.

Sign into 1Password CLI as your normal Mac user before first setup. When asked,
enter the SSH private-key reference. `op` exports it into Janina's private
`~/.ssh/id_ed25519`; existing keys are retained. Setup also signs into GitHub as
Janina through `gh` when needed and configures its Git credential helper in
`~/.gitconfig`.

Other users' homes are blocked. Android SDK setup is left out.

First setup seeds T3 settings from Slop's `t3-settings.json`; existing settings
are retained. Pair a client, sign into providers, and provision compatible iOS
runtimes and Android AVDs. launchd writes stdout and stderr to
`/var/log/janina-t3.log`.

Reruns leave the installed T3 version and running daemon untouched. Update T3
from the app's Update button (restart `system/de.chrissx.janina.t3` if an update
ever asks for a newer service launcher). FileVault still needs unlock; the
existing cmmss sleep policy stays unchanged.
