{ hostname, ... }:

# SSH client settings and per-host identities, separate from agent integration.
{
  programs.ssh = {
    enable = true;
    # Home Manager still injects an implicit "*" block and warns that it will
    # drop it. Nothing here depends on those values, so declare only what is
    # actually needed instead of freezing a copy of the defaults.
    enableDefaultConfig = false;

    # One key per machine, named after the host: the private key stays a plain
    # file in ~/.ssh (never in the store), this only points ssh at it. Keys here
    # use upstream directive names, they are rendered verbatim into the file.
    #
    # GitHub over port 443: connections to github.com:22 are closed during the
    # SSH handshake from this network (kex_exchange_identification) while
    # https://api.github.com and ssh.github.com:443 both work, so the alias points
    # at GitHub's documented alternate endpoint. Known_hosts therefore holds
    # [ssh.github.com]:443 rather than github.com.
    settings."github.com" = {
      HostName = "ssh.github.com";
      Port = 443;
      User = "git";
      IdentityFile = "~/.ssh/key_${hostname}";
      IdentitiesOnly = true;
    };
  };
}
