#!/bin/bash
# =============================================================================
# Docker Setup Script for NVIDIA Jetson Orin
# =============================================================================
# This script configures Docker for optimal AI workload performance on Jetson
#
# Usage: sudo ./setup-docker.sh [--data-root /path/to/storage]
#
# Options:
#   --data-root PATH    Set Docker data root to external storage (e.g., NVME)
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Parse arguments
DATA_ROOT=""
while [[ $# -gt 0 ]]; do
    case $1 in
        --data-root)
            DATA_ROOT="$2"
            shift 2
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

echo -e "${BLUE}=============================================${NC}"
echo -e "${BLUE}  Jetson Orin Docker Setup${NC}"
echo -e "${BLUE}=============================================${NC}"
echo

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Please run as root (sudo)${NC}"
    exit 1
fi

# Check if this is a Jetson device
if [ ! -f /etc/nv_tegra_release ]; then
    echo -e "${YELLOW}Warning: This doesn't appear to be a Jetson device${NC}"
    read -p "Continue anyway? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Backup existing daemon.json
DAEMON_JSON="/etc/docker/daemon.json"
if [ -f "$DAEMON_JSON" ]; then
    BACKUP_FILE="${DAEMON_JSON}.backup.$(date +%Y%m%d_%H%M%S)"
    echo -e "${YELLOW}Backing up existing daemon.json to ${BACKUP_FILE}${NC}"
    cp "$DAEMON_JSON" "$BACKUP_FILE"
fi

# Create new daemon.json configuration
echo -e "${GREEN}Configuring Docker daemon...${NC}"

if [ -n "$DATA_ROOT" ]; then
    # Check if data root exists
    if [ ! -d "$DATA_ROOT" ]; then
        echo -e "${YELLOW}Creating data root directory: ${DATA_ROOT}${NC}"
        mkdir -p "$DATA_ROOT"
    fi
    
    # Copy existing Docker data if it exists
    if [ -d "/var/lib/docker" ] && [ "$(ls -A /var/lib/docker 2>/dev/null)" ]; then
        echo -e "${YELLOW}Copying existing Docker data to ${DATA_ROOT}...${NC}"
        echo -e "${YELLOW}This may take a while...${NC}"
        rsync -aP /var/lib/docker/ "$DATA_ROOT/"
    fi
    
    cat > "$DAEMON_JSON" << EOF
{
    "runtimes": {
        "nvidia": {
            "path": "nvidia-container-runtime",
            "runtimeArgs": []
        }
    },
    "default-runtime": "nvidia",
    "data-root": "${DATA_ROOT}"
}
EOF
    echo -e "${GREEN}Docker data root set to: ${DATA_ROOT}${NC}"
else
    cat > "$DAEMON_JSON" << EOF
{
    "runtimes": {
        "nvidia": {
            "path": "nvidia-container-runtime",
            "runtimeArgs": []
        }
    },
    "default-runtime": "nvidia"
}
EOF
fi

echo -e "${GREEN}NVIDIA set as default Docker runtime${NC}"

# Add current user to docker group
CURRENT_USER=${SUDO_USER:-$USER}
if ! groups "$CURRENT_USER" | grep -q docker; then
    echo -e "${GREEN}Adding ${CURRENT_USER} to docker group...${NC}"
    usermod -aG docker "$CURRENT_USER"
    echo -e "${YELLOW}Note: Log out and back in for group changes to take effect${NC}"
else
    echo -e "${GREEN}User ${CURRENT_USER} is already in docker group${NC}"
fi

# Restart Docker service
echo -e "${GREEN}Restarting Docker service...${NC}"
systemctl restart docker

# Wait for Docker to start
sleep 3

# Verify configuration
echo
echo -e "${BLUE}Verifying Docker configuration...${NC}"
echo

DEFAULT_RUNTIME=$(docker info 2>/dev/null | grep "Default Runtime" | awk '{print $3}')
if [ "$DEFAULT_RUNTIME" == "nvidia" ]; then
    echo -e "${GREEN}✓ Default runtime: nvidia${NC}"
else
    echo -e "${RED}✗ Default runtime is not nvidia (got: ${DEFAULT_RUNTIME})${NC}"
fi

if [ -n "$DATA_ROOT" ]; then
    CURRENT_DATA_ROOT=$(docker info 2>/dev/null | grep "Docker Root Dir" | awk '{print $4}')
    if [ "$CURRENT_DATA_ROOT" == "$DATA_ROOT" ]; then
        echo -e "${GREEN}✓ Data root: ${DATA_ROOT}${NC}"
    else
        echo -e "${RED}✗ Data root mismatch (expected: ${DATA_ROOT}, got: ${CURRENT_DATA_ROOT})${NC}"
    fi
fi

echo
echo -e "${GREEN}=============================================${NC}"
echo -e "${GREEN}  Docker setup complete!${NC}"
echo -e "${GREEN}=============================================${NC}"
echo
echo -e "Next steps:"
echo -e "  1. Log out and back in (for docker group changes)"
echo -e "  2. Run: ${BLUE}docker info | grep -E '(Default Runtime|Docker Root)'${NC}"
echo -e "  3. Run: ${BLUE}docker run --rm dustynv/l4t-base:r36.2.0 nvidia-smi${NC}"
