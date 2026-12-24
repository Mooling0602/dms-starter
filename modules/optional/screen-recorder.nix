{ locale, pkgs, ... }:

# Home-manager module for screen region recording,
# can be imported in user space (home or user layer).

{
  home.packages = with pkgs; [
    grim
    slurp
    satty

    # region-record reports start and stop through notify-send. Without this the
    # script aborts on the "starting" notification before gpu-screen-recorder is
    # ever launched, because it runs under set -e.
    libnotify

    # virtual display mode utility
    wlr-randr
  ];

  # Region-recording toggle script (gpu-screen-recorder + slurp).
  # Invoked from the Mod+Alt+G binding of the active desktop: DMS keeps
  # it in the runtime ~/.config/niri/config.kdl (see the DMS with Niri section in
  # CONTEXT.md), the Noctalia niri compositor declares it in
  # modules/desktop/noctalia/compositor/niri/niri-config.kdl.
  # The first press selects a region with slurp and starts recording, the next
  # sends SIGINT to stop and flush the file.
  home.file.".local/bin/region-record" = {
    text = ''
      #!/usr/bin/env bash
      # Region recording toggle: Mod+Alt+G
      set -euo pipefail
      PIDFILE="/run/user/$UID/region-record.pid"
      DIR="$HOME/Videos/ScreenRecords"
      mkdir -p "$DIR"
      locale=${pkgs.lib.escapeShellArg locale}
      if [[ "$locale" == zh_CN* ]]; then
          title="选区录屏"
          started="开始录制"
          stopped="已停止并保存到"
      else
          title="Region recording"
          started="Recording"
          stopped="Stopped and saved to"
      fi

      if [[ -f "$PIDFILE" ]] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
          kill -INT "$(cat "$PIDFILE")" 2>/dev/null || true
          rm -f "$PIDFILE"
          notify-send -t 1500 "$title" "$stopped $DIR"
          exit 0
      fi
      rm -f "$PIDFILE"

      # slurp prints "X,Y WxH" -> gpu-screen-recorder wants "WxH+X+Y"
      GEOM="$(slurp)" || exit 0
      [[ -n "$GEOM" ]] || exit 0
      REGION="$(printf '%s\n' "$GEOM" | awk -F'[, x+]+' '{print $3"x"$4"+"$1"+"$2}')"

      FILE="$DIR/region-$(date +%Y%m%d_%H%M%S).mkv"
      notify-send -t 1500 "$title" "$started $GEOM"
      gpu-screen-recorder \
          -w region \
          -region "$REGION" \
          -f 60 \
          -k hevc \
          -q high \
          -a default_output \
          -o "$FILE" &
      echo $! > "$PIDFILE"
    '';
    executable = true;
  };
}
