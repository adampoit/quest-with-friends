#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
target="test"
image=wow-ui-sim:0.1.42-portable
published=0
while [[ $# -gt 0 ]]; do
	case "$1" in
	--preview)
		target=preview
		image=wow-ui-sim:0.1.42-preview
		;;
	--published) published=1 ;;
	*) break ;;
	esac
	shift
done

if [[ "$published" == 1 ]]; then
	if [[ -n $(git -C "$script_dir" status --porcelain -- simulator) ]]; then
		printf 'tools/simulator has uncommitted changes, so no published image matches it. Build without --published.\n' >&2
		exit 1
	fi
	# simulator-image.yml publishes under the same name.
	tree=$(git -C "$script_dir" rev-parse HEAD:./simulator)
	remote="ghcr.io/adampoit/quest-with-friends/wow-ui-sim:$target-$tree"
	docker pull --platform linux/amd64 "$remote"
	exec docker tag "$remote" "$image"
fi

exec docker build \
	--platform linux/amd64 \
	--target "$target" \
	--tag "$image" \
	"$@" \
	"$script_dir/simulator"
