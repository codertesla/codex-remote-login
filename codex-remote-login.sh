#!/usr/bin/env bash

# codex-remote-login.sh
# Automate Codex CLI remote authentication using an ephemeral SSH tunnel.
#
# GitHub: https://github.com/codertesla/codex-remote-login
# License: MIT
#
# Description:
# The `codex login` command requires a local browser to complete the OAuth flow.
# When running Codex CLI on a remote or headless server, the browser redirection 
# (to localhost:1455) fails because the callback port is on the remote machine.
#
# This script elegantly solves this by:
# 1. Establishing a background SSH tunnel mapping your local port to the remote port.
# 2. Triggering the `codex login` process on the remote server.
# 3. Allowing you to click the Auth URL on your local machine to complete login.
# 4. Automatically tearing down the SSH tunnel once you are done or interrupt the script.

set -e

# Terminal Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

if [ -z "$1" ]; then
    echo -e "${RED}Error: Remote SSH host not provided.${NC}"
    echo -e "Usage: $0 <ssh_host_or_alias>"
    echo -e "Examples:"
    echo -e "  $0 user@192.168.1.100"
    echo -e "  $0 my-dev-server"
    echo -e "  $0 -i ~/.ssh/my_key user@remote.com"
    exit 1
fi

# The last argument is assumed to be the SSH destination. 
# Everything else before it is passed as additional SSH arguments (e.g., -i key, -p port).
# For simplicity in this script, we treat everything passed as the SSH connection string.
SSH_TARGET="$@"
PORT=1455

echo -e "${BLUE}=== Codex CLI Remote Log-In Automator ===${NC}"

# 1. Kill any existing Codex instances on the remote server to prevent state mismatch
echo -e "${YELLOW}[1/4] Preparing remote server (stopping existing codex processes)...${NC}"
ssh $SSH_TARGET "pkill -f codex >/dev/null 2>&1 || true"

# 2. Establish SSH Tunnel in the background
echo -e "${YELLOW}[2/4] Establishing ephemeral SSH tunnel (Local $PORT -> Remote $PORT)...${NC}"
# Use a control socket to easily tear down the tunnel later
SOCKET_PATH="/tmp/codex-tunnel-socket-$$"
ssh -M -S "$SOCKET_PATH" -fnNT -L "$PORT:127.0.0.1:$PORT" $SSH_TARGET

# Ensure the tunnel is cleanly closed when the script exits (success or failure)
cleanup() {
    echo -e "\n${YELLOW}[4/4] Tearing down SSH tunnel...${NC}"
    ssh -S "$SOCKET_PATH" -O exit $SSH_TARGET 2>/dev/null || true
    rm -f "$SOCKET_PATH"
    echo -e "${GREEN}Authentication helper finished.${NC}"
}
trap cleanup EXIT

# 3. Trigger remote codex login 
echo -e "${YELLOW}[3/4] Initiating Codex login on remote server...${NC}"
echo -e "${GREEN}👉 Please click the Auth URL below to open it in your local browser.${NC}"
echo -e "${BLUE}(Waiting for authentication to complete. Press Ctrl+C to cancel and exit.)${NC}\n"

# Run codex login interactively so the user sees the output and URL
ssh -t $SSH_TARGET "codex login"
