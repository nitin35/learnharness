# Shared settings for the personal/ scripts — sourced, not executed.
#
# Layout (see personal/MAINTAINING.md):
#   ~/LearnHarnessData/          LH_HOME — everything that must survive
#     data/                      LH_DATA_DIR — lessons, graph, settings, prompt overrides
#     auth.json                  LH_AUTH_FILE — keys (plaintext, 0600)
#     backups/                   tar snapshots of data/
#     logs/                      server/electron logs
#     deployments.log            one line per deploy
#   <repo>/../learnharness-live  the deployed worktree the app runs from

LH_HOME="${LH_HOME:-$HOME/LearnHarnessData}"
LH_PORT="${LH_PORT:-3100}"
LH_DATA_DIR="$LH_HOME/data"
LH_AUTH_FILE="$LH_HOME/auth.json"
LH_PIDFILE="$LH_HOME/run/lh.pid"
# Present while deploy.sh is changing the live worktree; lh refuses to
# start a half-deployed build (left behind if a deploy is interrupted).
LH_DEPLOYING="$LH_HOME/run/deploying"

# Finder/Dock launches get a minimal PATH; node lives in Homebrew.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

die() {
	echo "error: $*" >&2
	exit 1
}

# True when the app (launcher or its server) is up — nothing may touch
# data/ or the live build while it is.
lh_running() {
	if [ -f "$LH_PIDFILE" ] && kill -0 "$(cat "$LH_PIDFILE")" 2>/dev/null; then
		return 0
	fi
	lsof -nP -iTCP:"$LH_PORT" -sTCP:LISTEN >/dev/null 2>&1
}

# Stop a server whose launcher was killed before it could clean up. It has
# no window, yet lh_running would count it as the app and refuse to launch.
# Only a server running from the given live worktree is touched.
stop_orphan_server() {
	local root pid
	root="$(cd "$1" && pwd -P)"
	if [ -f "$LH_PIDFILE" ] && kill -0 "$(cat "$LH_PIDFILE")" 2>/dev/null; then
		return 0
	fi
	for pid in $(lsof -nP -tiTCP:"$LH_PORT" -sTCP:LISTEN 2>/dev/null || true); do
		[ "$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p')" = "$root" ] || continue
		echo "stopping a server left over from an earlier launch (pid $pid)"
		kill "$pid" 2>/dev/null || true
		for _ in $(seq 40); do
			kill -0 "$pid" 2>/dev/null || break
			sleep 0.25
		done
	done
}
