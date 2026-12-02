# Janina

`cmmss/run` creates a locked, hidden `janina` account and starts current stable
T3 on port 3773 at boot. Janina uses Homebrew Bash.

Setup runs `base` and `janina` as Janina with `SKIP_BREW=1`, using root-owned
copies beside the launcher. `janina` shares Git and OpenCode settings with slop.
Configure Janina's own Git credentials and signing key in `~/.gitconfig`. Setup
skips package installation and leaves repository placement and `~/src` to you.
No kilobase or FVM setup runs.

Other users' homes are blocked. Android SDK setup is left out.

Device support is enabled. Pair a client, sign into providers, and provision
compatible iOS runtimes and Android AVDs. launchd writes stdout and stderr to
`/var/log/janina-t3.log`.

Reruns leave T3 running. Restart when idle to apply updates. FileVault still
needs unlock; the existing cmmss sleep policy stays unchanged.
