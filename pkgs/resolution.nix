{
  writeShellApplication,
  hyprland,
  identify-monitors,
  jq,
  libnotify,
  noctalia,
}:
writeShellApplication {
  name = "hypr-resolution";
  runtimeInputs = [
    hyprland # hyprctl
    identify-monitors
    jq
    libnotify # notify-send
    noctalia # noctalia dmenu
  ];
  text = ''
    monitors=$(hyprctl monitors -j)

    apply() { # output mode position scale
      hyprctl eval "hl.monitor({output = \"$1\", mode = \"$2\", position = \"$3\", scale = \"$4\"})"
    }

    identify="Identify monitors"
    identify_pid=""
    while true; do
      choice=$({
        jq -r '.[] | "\(.name), \(.width)x\(.height)@\(.refreshRate | round), scale \(.scale), \(.description)"' <<<"$monitors"
        echo "$identify"
      } | noctalia dmenu -p "Monitor") || exit 0
      [ -n "$choice" ] || exit 0
      [ "$choice" = "$identify" ] || break

      # Label the monitors and reopen the menu, so one can be picked while the
      # labels are still up. Replace any labels left from a previous round.
      [ -z "$identify_pid" ] || kill "$identify_pid" 2>/dev/null || true
      identify-monitors &
      identify_pid=$!
    done
    name=''${choice%%,*}

    monitor=$(jq -c --arg n "$name" '.[] | select(.name == $n)' <<<"$monitors")
    mode=$(jq -r '"\(.width)x\(.height)@\(.refreshRate)"' <<<"$monitor")
    position=$(jq -r '"\(.x)x\(.y)"' <<<"$monitor")
    scale=$(jq -r '.scale' <<<"$monitor")

    action=$(printf 'scale\nresolution\nposition\n' | noctalia dmenu -p "Change $name") || exit 0
    case "$action" in
    scale)
      new=$(printf '%s (current)\n1.0\n1.25\n1.5\n1.6\n2.0\n' "$scale" |
        noctalia dmenu -p "Scale for $name") || exit 0
      new=''${new% (current)}
      scale=$new
      ;;
    resolution)
      new=$(printf '%s (current)\n1920x1080@60\n2560x1440@60\n3840x2160@60\n' "$mode" |
        noctalia dmenu -p "Resolution for $name") || exit 0
      new=''${new% (current)}
      mode=$new
      ;;
    position)
      others=$(jq -r --arg n "$name" '.[] | select(.name != $n) | "\(.name), \(.description)"' <<<"$monitors")
      if [ -z "$others" ]; then
        notify-send "Display" "$name is the only monitor"
        exit 0
      fi
      side=$(printf 'right of\nleft of\nbelow\nabove\n' | noctalia dmenu -p "Move $name") || exit 0
      [ -n "$side" ] || exit 0
      ref=$(noctalia dmenu -p "Move $name $side" <<<"$others") || exit 0
      ref=''${ref%%,*}
      [ -n "$ref" ] || exit 0

      # Positions are in logical pixels, so a monitor's footprint is its mode
      # divided by its scale. Place $name against $ref's edge (top- or
      # left-aligned), then shift the whole layout so its top-left corner is
      # 0,0 again: this closes the gap the monitor left behind and keeps
      # positions from going negative.
      layout=$(jq -c --arg n "$name" --arg r "$ref" --arg s "$side" '
        def w: .width / .scale | round;
        def h: .height / .scale | round;
        (.[] | select(.name == $r)) as $ref
        | map(
            if .name != $n then .
            elif $s == "right of" then .x = ($ref.x + ($ref | w)) | .y = $ref.y
            elif $s == "left of" then .x = ($ref.x - w) | .y = $ref.y
            elif $s == "below" then .x = $ref.x | .y = ($ref.y + ($ref | h))
            else .x = $ref.x | .y = ($ref.y - h)
            end)
        | (map(.x) | min) as $dx
        | (map(.y) | min) as $dy
        | map(.x -= $dx | .y -= $dy)' <<<"$monitors")

      overlaps=$(jq -r --arg n "$name" '
        def w: .width / .scale | round;
        def h: .height / .scale | round;
        (.[] | select(.name == $n)) as $m
        | .[]
        | select(.name != $n
            and .x < $m.x + ($m | w) and $m.x < .x + w
            and .y < $m.y + ($m | h) and $m.y < .y + h)
        | .name' <<<"$layout" | paste -sd, -)

      failed=""
      # Only re-apply monitors whose position actually changed.
      while read -r out mode position scale; do
        result=$(apply "$out" "$mode" "$position" "$scale")
        [ "$result" = ok ] || failed="$failed $out: $result;"
      done < <(jq -r --argjson old "$monitors" '
        .[]
        | . as $m
        | select(($old[] | select(.name == $m.name) | [.x, .y]) != [$m.x, $m.y])
        | "\(.name) \(.width)x\(.height)@\(.refreshRate) \(.x)x\(.y) \(.scale)"' <<<"$layout")

      if [ -n "$failed" ]; then
        notify-send -u critical "Display" "Could not move $name $side $ref:$failed"
      elif [ -n "$overlaps" ]; then
        notify-send -u critical "Display" "$name moved $side $ref, but now overlaps $overlaps"
      else
        notify-send "Display" "$name moved $side $ref"
      fi
      exit 0
      ;;
    *) exit 0 ;;
    esac
    [ -n "$new" ] || exit 0

    result=$(apply "$name" "$mode" "$position" "$scale")
    if [ "$result" = ok ]; then
      notify-send "Display" "$name: $action set to $new"
    else
      notify-send -u critical "Display" "$name: could not set $action to $new: $result"
    fi
  '';
}
