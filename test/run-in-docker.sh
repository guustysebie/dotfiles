#!/usr/bin/env bash
# Runs install.sh in a fresh Ubuntu container and verifies the result.
# The docker step is skipped: docker inside docker is not what is being tested here.
#
# Usage: test/run-in-docker.sh   (prefix with sudo when your user is not in the docker group)
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="dotfiles-test"

docker build --tag "$IMAGE" --file "$DOTFILES_DIR/test/Dockerfile" "$DOTFILES_DIR"
docker run --rm "$IMAGE" bash -c './dotfiles/install.sh packages tools link shell && ./dotfiles/test/verify.sh'
