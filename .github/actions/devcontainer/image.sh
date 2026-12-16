#!/usr/bin/env bash
# Resolve the same version of the toolchain for every job that needs it.
set -euo pipefail

case "$TARGET" in
    linux|web) runtime=linux ;;
    steam) runtime=steam ;;
    *) echo "Unsupported container target: $TARGET" >&2; exit 1 ;;
esac

trusted=false
if [[ "$GITHUB_REF" == refs/heads/main && ( "$GITHUB_EVENT_NAME" == push || "$GITHUB_EVENT_NAME" == workflow_dispatch ) ]]; then
    trusted=true
fi
mode=${1:?expected publish or pull}
if [[ "$mode" != pull && ( "$mode" != publish || "$trusted" != true ) ]]; then
    echo "Only main builds can publish a devcontainer" >&2
    exit 1
fi

repo="ghcr.io/${GITHUB_REPOSITORY,,}-devcontainer"
# Match the Dockerfile's COPY inputs. Git includes paths, file modes and blob
# IDs, independent of checkout timestamps and the rest of the game's assets.
key=$(git ls-tree -rz HEAD -- .devcontainer/Dockerfile .devcontainer/Dockerfile.dockerignore \
    .github/actions/setup-godot/ | sha256sum)
tag="$repo:$runtime-amd64-${key%% *}"

# Keep registry credentials out of the checkout and the game test process.
DOCKER_CONFIG=$(mktemp -d)
export DOCKER_CONFIG
trap 'rm -rf "$DOCKER_CONFIG"' EXIT
printf '%s' "$GHCR_TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
unset GHCR_TOKEN

build() {
    docker build --platform linux/amd64 --build-arg "RUNTIME=$runtime" \
        --label "org.opencontainers.image.source=https://github.com/$GITHUB_REPOSITORY" \
        --file .devcontainer/Dockerfile --tag "$tag" .
}

lookup() {
    local manifest digest
    # Fetch only metadata. A missing tag is a cache miss, an outage is not.
    if ! manifest=$(docker buildx imagetools inspect "$tag" 2>&1); then
        case "${manifest,,}" in
            *": not found"|*"404 not found"*|*"manifest unknown"*|*"manifest_unknown"*) return 1 ;;
            *"denied"*|*"403 forbidden"*|*"401 unauthorized"*)
                # Fork tokens may have no read access to a private package.
                if [[ "$trusted" != true ]]; then return 1; fi ;;
        esac
        echo "$manifest" >&2
        exit 1
    fi
    digest=$(awk '$1 == "Digest:" {print $2; exit}' <<< "$manifest")
    if [[ ! "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]; then
        echo "No valid digest returned for $tag" >&2
        exit 1
    fi
    image="$repo@$digest"
}

if [[ "$mode" == publish ]]; then
    if ! lookup; then
        build
        docker push "$tag"
        lookup || { echo "Cannot resolve published $tag" >&2; exit 1; }
    fi
elif [[ "$trusted" == true ]]; then
    # A main build must use exactly the publisher's digest or fail closed.
    image=${IMAGE_REF:?missing published devcontainer}
    [[ "$image" == "$repo@"* && "${image#*@}" =~ ^sha256:[0-9a-f]{64}$ ]] || exit 1
    docker pull --platform linux/amd64 "$image"
elif lookup; then
    docker pull --platform linux/amd64 "$image"
else
    # A PR changing the Dockerfile must test its own inputs without publishing.
    build
    image=$tag
fi

echo "Using $image for $TARGET"
echo "image=$image" >> "$GITHUB_OUTPUT"
