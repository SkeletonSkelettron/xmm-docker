#!/usr/bin/env bash
# Usage: start_runner.sh QUEUEDIR [TITLE]
# Opens a visible terminal window that initialises HEASoft + SAS and then runs sas_runner.sh on QUEUEDIR,
# so every job dropped into the queue later runs, one after another, in that same window.
#   SAS_INIT      commands run first, in an interactive shell (default: "heainit; setsas", the usual aliases)
#   TERMINAL_CMD  terminal emulator to use (default: first found of ghostty alacritty konsole gnome-terminal xterm)
# The window stays open (an interactive shell follows) if the runner is stopped with Ctrl-C.
queue=$1; title=${2:-XMM SAS runner}
[ -n "$queue" ] || { echo "usage: $0 QUEUEDIR [TITLE]" >&2; exit 1; }
mkdir -p "$queue/done"
queue=$(cd "$queue" && pwd)
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
init=${SAS_INIT:-heainit; setsas}
sh=${SHELL:-bash}

term=$TERMINAL_CMD
if [ -z "$term" ]; then
    for t in ghostty alacritty konsole gnome-terminal xterm; do command -v "$t" >/dev/null && { term=$t; break; }; done
fi
[ -n "$term" ] || { echo "no terminal emulator found; set TERMINAL_CMD" >&2; exit 1; }

cmd="$init; bash '$here/sas_runner.sh' '$queue'; exec $sh"
case $(basename "$term") in
    gnome-terminal) args=(--title="$title" -- "$sh" -ic "$cmd") ;;
    alacritty)      args=(--title "$title" -e "$sh" -ic "$cmd") ;;
    ghostty)        args=(--title="$title" -e "$sh" -ic "$cmd") ;;
    xterm)          args=(-T "$title" -e "$sh" -ic "$cmd") ;;
    *)              args=(-e "$sh" -ic "$cmd") ;;
esac
setsid nohup "$term" "${args[@]}" > "$queue/terminal.log" 2>&1 < /dev/null &
echo "started $term (pid $!) running sas_runner.sh on $queue"
