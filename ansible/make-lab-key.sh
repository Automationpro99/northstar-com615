#!/usr/bin/env bash
# Creates the lab SSH key (if missing) and copies its public half into linux-target/ for the Docker build.
cd "$(dirname "$0")"
[ -f ~/.ssh/nel_lab_ed25519 ] || ssh-keygen -t ed25519 -f ~/.ssh/nel_lab_ed25519 -N "" -C nel-lab
cp ~/.ssh/nel_lab_ed25519.pub linux-target/nel_lab_ed25519.pub
echo "Key ready: ~/.ssh/nel_lab_ed25519"
