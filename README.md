# Dendritic dotfiles

Declarative Nix flake for macOS (nix-darwin) and NixOS. Layout follows the [dendritic](https://github.com/mightyiam/dendritic) pattern: one feature per module under `modules/`, thin hosts under `hosts/`, topology in `modules/host-topology-den.nix`.

## Clone

| Platform           | Path                        |
| ------------------ | --------------------------- |
| macOS (nix-darwin) | `/etc/nix-darwin/.dotfiles` |
| NixOS              | `/etc/nixos/.dotfiles`      |

```bash
# macOS
sudo git clone git@github.com:aspauldingcode/.dotfiles.git /etc/nix-darwin/.dotfiles
cd /etc/nix-darwin/.dotfiles && nh darwin switch -H mba .

# NixOS
sudo git clone git@github.com:aspauldingcode/.dotfiles.git /etc/nixos/.dotfiles
cd /etc/nixos/.dotfiles && nh os switch -H sliceanddice .
```

Or: `nix run github:aspauldingcode/.dotfiles#install`

## Automatic apply

With `dendritic.autoApply.enable = true` (mba + sliceanddice):

1. **Home Manager `services.git-sync`** pulls from GitHub on an interval.
2. **`dendritic-auto-apply`** (launchd / systemd timer) runs `nix flake update` then `nh … switch` when the tree is clean.

Local edits: commit and push with git; machines pull and switch on their own. Dirty trees skip apply (no forced merges). No menubar/tray helpers.

## Channel update notify

Community [nixos-update-notify](https://github.com/erichelgeson/nixos-update-notify) (launchd on mba, systemd timer on sliceanddice) watches Prometheus `nixos-26.11` and desktop-notifies when the channel tip moves past the running system. One-shot CLI: `dendritic-update-check` (or `--force`).

## Hosts

Only **mba** (aarch64-darwin) and **sliceanddice** (x86_64-linux). Flake tracks **nixos-26.11** (current stable).

## Docs

- [Pass + SecretSpec](docs/pass-secretspec.md)
- [Wi-Fi](docs/wifi.md)
- [Dendritic pattern](docs/dendritic-nix/README.md)
- [sops-nix](docs/sops-nix/README.md)
