#!/bin/bash
set -euo pipefail

readonly SERVICE_NAME='git-signing-key.service'
readonly RULE_NAME='99-git-signing-key.rules'
readonly UNIT_DIR='/etc/systemd/system'
readonly RULE_DIR='/etc/udev/rules.d'
readonly CONFIG_FILE="$HOME/.gitconfig-github-local"
readonly KEY_PREFIX='id_ed25519_sk_rk_'
readonly VERIFY_ATTEMPTS=5
readonly LINE_DELAY=0.15
readonly SELECTION_MESSAGE='^Git signing is configured for the connected YubiKey\.$'

if [[ -t 1 && "${TERM:-dumb}" != dumb && ! -v NO_COLOR ]]; then
  readonly BOLD=$'\033[1m' RESET=$'\033[0m' CYAN=$'\033[36m'
  readonly GREEN=$'\033[32m' YELLOW=$'\033[33m' RED=$'\033[31m'
else
  readonly BOLD='' RESET='' CYAN='' GREEN='' YELLOW='' RED=''
fi

line() {
  printf '%s\n' "$*"
  if [[ -t 1 && "${TERM:-dumb}" != dumb ]]; then
    sleep "$LINE_DELAY"
  fi
}

heading() {
  echo
  line "$BOLD$1$RESET"
}

status() {
  line "  $1[$2]$RESET $3"
}

ask() {
  printf '\n  %s>%s %s ' "$CYAN" "$RESET" "$1"
  read -r answer
}

fail() {
  status "$RED" 'ERROR' "$*" >&2
  exit 1
}

if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
  cat <<'TEXT'
Usage: install.sh [--check]

Install automatic Git signing-key selection for the current Linux user.
Run as your normal user; only system installation and reloads use sudo.
Stow the yubikey package first so select-git-signing-key is installed.

--check validates the configuration without sudo or system changes.
TEXT
  exit 0
fi
(( $# <= 1 )) || fail 'Expected no arguments or --check.'
[[ "${1:-}" == '' || "$1" == --check ]] || fail 'Expected no arguments or --check.'
[[ "$(uname -s)" == Linux ]] || fail 'This installer is Linux-only.'
(( EUID != 0 )) || fail 'Run as your normal user, without sudo.'

echo
line "${BOLD}${CYAN}YubiKey Git signing${RESET}"
line 'Automatic key selection when you plug in a YubiKey.'
heading '1 / 3  Check setup'

for cmd in git ssh-keygen ykman systemctl systemd-analyze udevadm journalctl sudo; do
  command -v "$cmd" >/dev/null || fail "Required command not found: $cmd."
done
status "$GREEN" 'OK' 'Required tools found.'

user=$(id -un)
[[ "$user" =~ ^[[:alnum:]_.-]+[$]?$ && "$HOME" =~ ^/[[:alnum:]_./-]+$ ]] ||
  fail 'Account name or home path needs escaping not supported by this installer.'
[[ -x "$HOME/.local/bin/select-git-signing-key" ]] ||
  fail 'Stow the yubikey package first: select-git-signing-key is not installed.'
status "$GREEN" 'OK' 'Key-selection helper found.'

script_dir=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
source_dir="$script_dir/system/git-signing-key"
[[ -f "$source_dir/$SERVICE_NAME.in" && -f "$source_dir/$RULE_NAME" ]] ||
  fail 'Service template or udev rule is missing from the dotfiles checkout.'

umask 077
temp_dir=$(mktemp -d)
trap 'rm -f -- "$temp_dir/$SERVICE_NAME"; rmdir -- "$temp_dir"' EXIT
sed -e "s|@USER@|$user|g" -e "s|@HOME@|$HOME|g" \
  "$source_dir/$SERVICE_NAME.in" > "$temp_dir/$SERVICE_NAME"
status "$CYAN" 'CHECK' 'Validating the service...'
systemd-analyze verify "$temp_dir/$SERVICE_NAME"
status "$GREEN" 'OK' 'Service configuration is valid.'
udevadm verify --no-summary "$source_dir/$RULE_NAME"
status "$GREEN" 'OK' 'Device-trigger rule is valid.'

if [[ "${1:-}" == --check ]]; then
  status "$GREEN" 'OK' "Configuration validated for $user. Nothing installed."
  exit 0
fi

heading '2 / 3  Install'
line "  The helper runs as $user, not root."
line '  Sudo is needed to install the system files and reload configuration.'
sudo install -D -o root -g root -m 0644 "$temp_dir/$SERVICE_NAME" "$UNIT_DIR/$SERVICE_NAME"
status "$GREEN" 'OK' 'Service installed.'
sudo install -D -o root -g root -m 0644 "$source_dir/$RULE_NAME" "$RULE_DIR/$RULE_NAME"
status "$GREEN" 'OK' 'Device-trigger rule installed.'
sudo systemctl daemon-reload
status "$GREEN" 'OK' 'Systemd configuration reloaded.'
sudo udevadm control --reload-rules
status "$GREEN" 'OK' 'Installed. The automatic device trigger is active.'
heading '3 / 3  Test your key'
line '  We will check the connected key and Git selection for you.'
line '  Do not run select-git-signing-key manually during this test.'

verified_any=false
while true; do
  cursor_output=$(journalctl --quiet --lines=0 --show-cursor) ||
    fail 'Installation succeeded, but the service journal could not be read for verification.'
  cursor=${cursor_output##*-- cursor: }
  [[ -n "$cursor" && "$cursor" != "$cursor_output" ]] ||
    fail 'Installation succeeded, but no journal cursor was available for verification.'

  line "  ${BOLD}Unplug your YubiKey, then plug in exactly one key.${RESET}"
  if ! ask 'Press Enter when connected, or q to finish:' || [[ "$answer" == q ]]; then
    break
  fi

  status "$CYAN" 'CHECK' 'Waiting for automatic selection...'
  verified=false
  serial=''
  selected=''
  reported_serial=''
  reported_selection=''
  for ((attempt = 1; attempt <= VERIFY_ATTEMPTS; attempt++)); do
    if serial=$(ykman list --serials); then
      if [[ "$serial" =~ ^[0-9]+$ && "$serial" != "$reported_serial" ]]; then
        line "  YubiKey: $serial"
        reported_serial=$serial
      fi
      selected=$(git config --file "$CONFIG_FILE" --get user.signingkey || true)
      if [[ -n "$selected" && "$selected" != "$reported_selection" ]]; then
        line "  Git key: $selected"
        reported_selection=$selected
      fi
      expected="~/.ssh/$KEY_PREFIX$serial.pub"
      if [[ "$serial" =~ ^[0-9]+$ && "$selected" == "$expected" ]] &&
        journalctl --quiet --unit="$SERVICE_NAME" --after-cursor="$cursor" \
          --grep="$SELECTION_MESSAGE" --no-pager --output=cat | grep -q .; then
        verified=true
        break
      fi
    fi
    if (( attempt < VERIFY_ATTEMPTS )); then sleep 1; fi
  done

  if "$verified"; then
    verified_any=true
    echo
    status "$GREEN" 'OK' 'Plugging in the YubiKey automatically selected the matching Git signing key.'
    prompt='Test another key? [y/N]:'
  else
    echo
    status "$YELLOW" 'NOT VERIFIED' 'Installation succeeded, but automatic selection was not confirmed.'
    if [[ -z "$serial" ]]; then
      line '  No YubiKey serial was detected.'
    elif [[ ! "$serial" =~ ^[0-9]+$ ]]; then
      line '  Keep only one YubiKey connected.'
    elif [[ "$selected" != "~/.ssh/$KEY_PREFIX$serial.pub" ]]; then
      line '  The detected serial does not match the configured signing-key filename.'
    else
      line '  The filename matches, but no new successful service run was observed.'
    fi
    heading 'Service details'
    journalctl --quiet --unit="$SERVICE_NAME" --after-cursor="$cursor" \
      --lines=10 --no-pager --output=cat | while IFS= read -r message; do line "  $message"; done || true
    prompt='Reconnect the key and try again? [y/N]:'
  fi
  if ! ask "$prompt" || [[ "$answer" != [yY] && "$answer" != [yY][eE][sS] ]]; then
    break
  fi
done

heading 'Finished'
if "$verified_any"; then
  status "$GREEN" 'READY' 'Setup complete. Automatic key selection is working.'
else
  status "$YELLOW" 'INSTALLED' 'Automatic selection was not verified in this run.'
fi
