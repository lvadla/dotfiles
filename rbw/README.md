# RBW helpers

From the dotfiles checkout, run `stow -vR rbw -t ~` to put both commands on your path. Set up `rbw` for your Bitwarden vault first.

- `rbw-add` creates a login with a generated password and copies the password to the Wayland clipboard. Requires `wl-copy`.
- `rbw-fzf` searches vault items and opens the selected entry in `jless`. Requires `fzf`, `jq`, and `jless`.
