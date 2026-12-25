# >>> nerv-unit-01 greeting >>>
# NERV // MAGI greeting for newly opened interactive terminals (nerv-unit-01 theme).
# kitty: the Unit-01 face (logo set in nerv.jsonc); other terminals: oni-mask text logo.
if [[ $- == *i* && -z "${OMARCHY_TERMINAL_GREETING_SHOWN:-}" ]]; then
  export OMARCHY_TERMINAL_GREETING_SHOWN=1
  printf '\033]0;NERV // MAGI TERMINAL\007'
  if command -v fastfetch >/dev/null 2>&1; then
    if [[ $TERM == xterm-kitty && -z ${TMUX:-} ]]; then
      fastfetch -c "$HOME/.config/fastfetch/nerv.jsonc"
    else
      fastfetch -c "$HOME/.config/fastfetch/nerv.jsonc" \
        --file "$HOME/.config/fastfetch/oni-mask.txt" --logo-color-1 red
    fi
  fi
fi
# <<< nerv-unit-01 greeting <<<
