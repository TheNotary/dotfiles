
_net_stat() {
	awk -F'\t' '
		function colored_net(net, text) {
			text = sprintf("%d", net)
			if (net > 0) return "\033[32m" text "\033[0m"
			if (net < 0) return "\033[33m" text "\033[0m"
			return text
		}
		function print_net(net, padding) {
			padding = 6 - length(sprintf("%d", net))
			printf "%*s%s", padding, "", colored_net(net)
		}
		$1 != "-" {
			if (!printed) {
				print "Net Added Deleted File"
				print "--- ----- ------- ----"
				printed = 1
			}
			net = $1 - $2
			print_net(net)
			printf " %5d %7d %s\n", $1, $2, $3
			added += $1
			deleted += $2
		}
		END {
			if (printed) {
				print "---"
				total = added - deleted
				print_net(total)
				printf " %5d %7d Total\n", added, deleted
			}
		}';
}
git-show-stat() { git show --numstat --format= "$@" | _net_stat; }
git-diff-stat() { git diff --numstat "$@" | _net_stat; }
