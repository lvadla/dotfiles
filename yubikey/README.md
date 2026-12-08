# YubiKey Git signing

This package configures OpenSSH and KDE touch prompts on Linux and provides the helper that switches Git's signing key when you plug in a YubiKey. Keep the shared `git` and `ssh` packages for Git and SSH settings.

## OpenSSH agent

Install the OpenSSH package that provides the systemd user units `ssh-agent.service` and `ssh-agent.socket`, and install KDE's `ksshaskpass`. From the dotfiles checkout, stow the package and start the agent with the graphical session:

```bash
stow -vR yubikey -t ~
systemctl --user daemon-reload
systemctl --user add-wants graphical-session.target ssh-agent.service
systemctl --user start ssh-agent.service
```

The agent loads the `id_ed25519_sk_rk_*` key files in your SSH directory that have a matching `.pub` file. Git still chooses which key to use through `user.signingKey`.

With the `zsh` package stowed, a new Ghostty shell uses the systemd agent socket if it exists and no `SSH_AUTH_SOCK` was inherited. Pi inherits that setting when started from the shell. An existing agent is left alone. Run `ssh-add -l` in a fresh Ghostty shell to check which keys it sees.

## Automatic key selection

Run `yubikey/install.sh --check` to validate or `yubikey/install.sh` to install the udev rule and system service. These system files are not managed by Stow. If they were already installed, there is no need to reinstall them: the helper still lives at `$HOME/.local/bin/select-git-signing-key`. See [the installer notes](system/git-signing-key/README.md) for details.
