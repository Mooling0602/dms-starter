{ ... }:

{
  # For a normal user the firewall is not very useful and causes many errors, especially with a router.
  networking.firewall.enable = false;

  # You need Internet!
  networking.networkmanager.enable = true;

  networking.hosts = {
    # Add your hosts config here, or in hosts/<hostname>
  };

}
