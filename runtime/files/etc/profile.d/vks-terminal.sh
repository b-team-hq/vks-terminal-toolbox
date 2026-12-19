# VKS toolbox: what an interactive login shell shows first (the cluster, and when the toolbox ends by
# itself, if it does), and the clear it offers.
case $- in *i*) ;; *) return 0 ;; esac
/usr/local/bin/toolbox info --brief
# An image without ncurses' tools has no clear; this does what it would.
command -v clear >/dev/null 2>&1 || clear() { printf '\033[H\033[2J\033[3J'; }
