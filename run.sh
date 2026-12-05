#!/usr/bin/env bash
#
# Runs a command inside the steamrt4 SDK container with the checkout this folder sits in
# mounted at its own path, building the image first when it is missing or its definition
# changed. This folder is expected at tools/steamrt of that checkout.
#
#   tools/steamrt/run.sh <command> [arguments]
#   tools/steamrt/run.sh bash                 an interactive shell
#   MIKAN_STEAMRT_IMAGE=platform tools/steamrt/run.sh <command>
#                                             the Platform image, which is what a player's
#                                             machine runs a title in, with nothing added
#
# The checkout says what it needs in tools/steamrt-project:
#
#   provision.sh   run once as root while the image is built, to add the project's build
#                  packages over the SDK image
#   config.sh      sourced here. It sets
#                    STEAMRT_IMAGE_NAME   the local image's name
#                    STEAMRT_TREES        the folders of the checkout the container gets
#                                         copies of its own of, as a bash array
#                    STEAMRT_PODMAN_ARGS  further arguments to podman run, as a bash array,
#                                         optional
#
# Each folder in STEAMRT_TREES is a folder under build-steamrt/ on the host, mounted over
# the checkout's folder of that name, so nothing inside the container needs a different path
# and the host's own trees are untouched. The container's home folder is kept there too,
# which is where tools keep their caches from one run to the next.

set -euo pipefail

TOOLING_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT_PATH="$(cd "${TOOLING_PATH}/../.." && pwd)"
PROJECT_PATH="${REPO_ROOT_PATH}/tools/steamrt-project"
STEAMRT_BUILD="$(sed -n 's/^ARG steamrt_build=//p' "${TOOLING_PATH}/Dockerfile")"
HOST_TREES_PATH="${REPO_ROOT_PATH}/build-steamrt"

if [[ ! -f "${PROJECT_PATH}/config.sh" || ! -f "${PROJECT_PATH}/provision.sh" ]]; then
	echo "run.sh: ${PROJECT_PATH} needs a config.sh and a provision.sh" >&2
	exit 1
fi

STEAMRT_IMAGE_NAME=""
STEAMRT_TREES=()
STEAMRT_PODMAN_ARGS=()
# shellcheck source=/dev/null
source "${PROJECT_PATH}/config.sh"

if [[ -z "${STEAMRT_IMAGE_NAME}" || "${#STEAMRT_TREES[@]}" -eq 0 ]]; then
	echo "run.sh: ${PROJECT_PATH}/config.sh must set STEAMRT_IMAGE_NAME and STEAMRT_TREES" >&2
	exit 1
fi

if [[ "${MIKAN_STEAMRT_IMAGE:-sdk}" == "platform" ]]; then
	IMAGE="registry.gitlab.steamos.cloud/steamrt/steamrt4/platform:${STEAMRT_BUILD}"
else
	# Tagged by the definition's content, so an edit to either file builds a new image
	DEFINITION_HASH="$(cat "${TOOLING_PATH}/Dockerfile" "${PROJECT_PATH}/provision.sh" | sha256sum | cut -c1-12)"
	IMAGE="${STEAMRT_IMAGE_NAME}:${DEFINITION_HASH}"
	if ! podman image exists "${IMAGE}"; then
		# The two files come from different folders, so the build gets a context holding both
		CONTEXT_PATH="$(mktemp -d)"
		trap 'rm -rf "${CONTEXT_PATH}"' EXIT
		cp "${TOOLING_PATH}/Dockerfile" "${PROJECT_PATH}/provision.sh" "${CONTEXT_PATH}/"
		podman build -t "${IMAGE}" "${CONTEXT_PATH}"
		rm -rf "${CONTEXT_PATH}"
		trap - EXIT
	fi
fi

TREE_ARGS=()
for tree in "${STEAMRT_TREES[@]}"; do
	mkdir -p "${HOST_TREES_PATH}/${tree}"
	TREE_ARGS+=(-v "${HOST_TREES_PATH}/${tree}:${REPO_ROOT_PATH}/${tree}")
done
mkdir -p "${HOST_TREES_PATH}/home"

TTY_ARGS=()
if [[ -t 0 && -t 1 ]]; then
	TTY_ARGS=(-it)
fi

# keep-id maps the host user to itself inside, so what the build writes is owned by that
# user on the host
# MIKAN_STEAMRT_PODMAN_ARGS adds arguments to podman run, e.g. --memory=8g on a small machine
# shellcheck disable=SC2086
exec podman run --rm "${TTY_ARGS[@]}" ${MIKAN_STEAMRT_PODMAN_ARGS:-} "${STEAMRT_PODMAN_ARGS[@]}" \
	--userns=keep-id \
	-v "${REPO_ROOT_PATH}:${REPO_ROOT_PATH}" \
	"${TREE_ARGS[@]}" \
	-v "${HOST_TREES_PATH}/home:/home/steamrt" -e HOME=/home/steamrt \
	-w "${REPO_ROOT_PATH}" \
	"${IMAGE}" "$@"
