{ ... }:

{
  # gpu-screen-recorder escalates its KMS helper through pkexec: the nixpkgs
  # wrapper prepends /run/wrappers/bin to PATH and the binary execs pkexec, so
  # the passwordless rule in the desktop layers only has an effect when that
  # wrapper exists. This nixpkgs keeps it opt in
  # (security.polkit.enablePkexecWrapper defaults to false), so it is enabled
  # here, and every call still passes through polkit: an action only proceeds
  # when a rule grants it or the authentication agent approves a prompt.
  #
  # The wrapper itself grants no permissions: every call still goes through
  # polkit rules or authentication. It is enabled here because desktop layers
  # rely on pkexec for privileged graphical helpers. See MAINTENANCE.md,
  # "setuid pkexec wrapper", for the removal conditions.
  security.polkit.enablePkexecWrapper = true;
}
