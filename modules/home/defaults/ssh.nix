{ config, pkgs, ... }:

# Home Manager module for the SSH agent and keyring integration.

let
  libsecret = pkgs.libsecret;
  agentSocket = config.services.ssh-agent.socket;

  # ssh-add only receives the prompt text, never the key it is unlocking, so the
  # key name comes in through the environment from the loop below. A missing
  # entry exits non-zero, which makes ssh-add fall back to its own prompt
  # instead of adding the key with an empty passphrase.
  askpass = pkgs.writeShellScript "ssh-keyring-askpass" ''
    set -eu
    exec ${libsecret}/bin/secret-tool lookup service ssh-key key "''${SSH_ADD_KEY_NAME:?}"
  '';

  # Runs once per login, after the agent exists. Keys without a stored
  # passphrase are skipped: the unit still succeeds, and ssh asks for the
  # passphrase itself as before.
  addKeys = pkgs.writeShellScript "ssh-add-keyring-keys" ''
    set -euo pipefail

    shopt -s nullglob
    for key in "$HOME"/.ssh/key_*; do
      [[ $key == *.pub ]] && continue
      [[ -f $key ]] || continue
      name=''${key##*/}

      # Skip what the agent already holds, so restarts and repeat activations
      # do not pile up duplicate identities.
      if [[ -f $key.pub ]]; then
        fingerprint=$(${pkgs.openssh}/bin/ssh-keygen -lf "$key.pub" | ${pkgs.gawk}/bin/awk '{ print $2 }')
        if ${pkgs.openssh}/bin/ssh-add -l | ${pkgs.gnugrep}/bin/grep -qF "$fingerprint"; then
          continue
        fi
      fi

      if ! SSH_ADD_KEY_NAME=$name \
        SSH_ASKPASS=${askpass} \
        SSH_ASKPASS_REQUIRE=force \
        ${pkgs.coreutils}/bin/timeout 10 ${pkgs.openssh}/bin/ssh-add "$key" </dev/null >/dev/null 2>&1
      then
        echo "no passphrase for $name in the login keyring, skipping it" >&2
      fi
    done
  '';

  # One-off helper: store a key's passphrase in the login keyring. Reading it
  # from the terminal is the only time the passphrase is typed.
  storePassphrase = pkgs.writeShellScriptBin "ssh-keyring-store" ''
    set -eu
    name=''${1:?usage: ssh-keyring-store <name of a key in ~/.ssh>}
    read -rsp "Passphrase for $name: " pass
    echo
    printf '%s' "$pass" \
      | ${libsecret}/bin/secret-tool store \
          --label="SSH key passphrase: $name" service ssh-key key "$name"
  '';
in
{
  imports = [ ./ssh-hosts.nix ];

  services.ssh-agent.enable = true;

  # Fish is enabled by NixOS, not Home Manager. SSH logins do not inherit
  # the systemd user environment. Keep any forwarded agent intact.
  xdg.configFile."fish/conf.d/ssh-agent-socket.fish".text = ''
    if test -z "$SSH_AUTH_SOCK"; and test -n "$XDG_RUNTIME_DIR"
      set -gx SSH_AUTH_SOCK "$XDG_RUNTIME_DIR/${agentSocket}"
    end
  '';

  # The passphrase of each key lives in the login keyring, which PAM unlocks at
  # login. The agent itself stays in memory, so the keys are reloaded into it on
  # every login by the unit below.
  home.packages = [
    libsecret
    storePassphrase
  ];

  systemd.user.services.ssh-add-keyring = {
    Unit = {
      Description = "Load SSH keys from the login keyring";
      # The agent has to exist before identities can be added. The keyring is
      # unlocked by PAM during login, so there is nothing to wait for there.
      Requires = [ "ssh-agent.service" ];
      After = [ "ssh-agent.service" ];
    };
    Service = {
      Type = "oneshot";
      # The agent's socket, independent of whatever this unit inherited.
      Environment = [ "SSH_AUTH_SOCK=%t/${agentSocket}" ];
      ExecStart = "${addKeys}";
    };
    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.sessionVariables = {
    SSH_ASKPASS = "${pkgs.seahorse}/libexec/seahorse/ssh-askpass";

    # qtkeychain reuses Chromium's desktop-environment detection (its source
    # says "derived from chromium, base/nix/xdg_util.cc"): KDE picks KWallet,
    # while niri matches no enum, falls into DesktopEnv_Other and picks
    # libsecret. ksshaskpass stores passwords under the org.qt.keychain schema,
    # landing in the Secret Service store (oo7, see modules/system/keyring.nix);
    # after switching to KDE, qtkeychain looks in
    # KWallet instead, finds nothing and can only prompt, so auto-unlock breaks.
    # Pinning libsecret makes both desktops share one store. See MAINTENANCE.md.
    QTKEYCHAIN_BACKEND = "libsecret";
  };
}
