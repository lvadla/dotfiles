# Automatic Git signing-key selection (Linux)

The udev rule starts a system service when a Yubico USB device is connected. The service runs `select-git-signing-key` as the configured user, not root. It selects the sole connected YubiKey using existing serial-named SSH key files and updates the machine-local GitHub signing configuration.

## Installation

Stow the `yubikey` package first to install the helper. The installer and system files are excluded from Stow.

From your dotfiles checkout, run `yubikey/install.sh --check` to validate without installing anything. Run `yubikey/install.sh` as your normal user to install. It renders the service with your account name and home directory, validates it, and uses sudo to install root-owned files under `/etc/systemd/system/` and `/etc/udev/rules.d/`, both with mode 0644. It then reloads systemd and udev and walks through verification: reconnect one key when prompted, and the installer checks its serial, the selected Git key, and a new successful service run. It offers to test another key or retry a failed check. Verification can be skipped without undoing installation. Temporary files are removed when the installer exits. The service supports one configured user per machine.

There is no boot enablement: udev starts the service on device insertion. Do not run `select-git-signing-key` manually during the guided test, since the test is intended to verify automatic selection. Outside that test, the helper can be run manually for an already-connected key.

## Behavior

Selection runs on insertion, not removal. No device or multiple devices causes the helper to leave the previous setting unchanged. Removing the selected device does not disable mandatory signing; signing fails until the matching device is available or another identity is selected.

The helper must already be executable and `ykman`, `git`, and `ssh-keygen` available in the service environment. The configured user needs normal access to the YubiKey. The service performs no signing, so selecting an identity should not require a touch or PIN.

Inspect results with `journalctl -u git-signing-key.service`. Do not run the user-writable helper as root. macOS does not install these files and can retain a fixed machine-local signing identity.
