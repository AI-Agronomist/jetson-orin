#!/bin/bash
# =============================================================================
# System Setup Script for NVIDIA Jetson Orin AI Workloads
# =============================================================================
# Optimizes Jetson Orin for running AI/ML workloads
#
# Usage: sudo ./setup-system.sh [options]
#
# Options:
#   --swap SIZE       Create swap file of SIZE (e.g., 16G, 32G)
#   --swap-path PATH  Path for swap file (default: /mnt)
#   --max-power       Set power mode to MAXN
#   --disable-gui     Disable desktop GUI to save memory
#   --enable-gui      Re-enable desktop GUI
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
SWAP_SIZE=""
SWAP_PATH="/mnt"
SET_MAX_POWER=false
DISABLE_GUI=false
ENABLE_GUI=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --swap)
            SWAP_SIZE="$2"
            shift 2
            ;;
        --swap-path)
            SWAP_PATH="$2"
            shift 2
            ;;
        --max-power)
            SET_MAX_POWER=true
            shift
            ;;
        --disable-gui)
            DISABLE_GUI=true
            shift
            ;;
        --enable-gui)
            ENABLE_GUI=true
            shift
            ;;
        -h|--help)
            echo "Usage: sudo $0 [options]"
            echo
            echo "Options:"
            echo "  --swap SIZE       Create swap file (e.g., 16G, 32G)"
            echo "  --swap-path PATH  Path for swap file (default: /mnt)"
            echo "  --max-power       Set power mode to MAXN"
            echo "  --disable-gui     Disable desktop GUI to save memory"
            echo "  --enable-gui      Re-enable desktop GUI"
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

echo -e "${BLUE}=============================================${NC}"
echo -e "${BLUE}  Jetson Orin System Setup${NC}"
echo -e "${BLUE}=============================================${NC}"
echo

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Please run as root (sudo)${NC}"
    exit 1
fi

# Display current system info
echo -e "${BLUE}Current System Status:${NC}"
echo -e "  Memory: $(free -h | awk '/^Mem:/ {print $2}') total, $(free -h | awk '/^Mem:/ {print $7}') available"
echo -e "  Swap: $(free -h | awk '/^Swap:/ {print $2}') total"

if command -v nvpmodel &> /dev/null; then
    CURRENT_MODE=$(nvpmodel -q 2>/dev/null | head -1 | cut -d: -f2 | xargs)
    echo -e "  Power Mode: ${CURRENT_MODE}"
fi
echo

# =============================================================================
# Configure Swap
# =============================================================================
if [ -n "$SWAP_SIZE" ]; then
    SWAP_FILE="${SWAP_PATH}/${SWAP_SIZE}.swap"
    
    echo -e "${GREEN}Configuring swap (${SWAP_SIZE})...${NC}"
    
    # Disable zram if enabled
    if systemctl is-enabled nvzramconfig &> /dev/null 2>&1; then
        echo -e "${YELLOW}Disabling nvzramconfig (zram)...${NC}"
        systemctl disable nvzramconfig || true
    fi
    
    # Check if swap file already exists
    if [ -f "$SWAP_FILE" ]; then
        echo -e "${YELLOW}Swap file already exists: ${SWAP_FILE}${NC}"
        read -p "Remove and recreate? (y/N) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            swapoff "$SWAP_FILE" 2>/dev/null || true
            rm -f "$SWAP_FILE"
        else
            echo -e "${YELLOW}Skipping swap configuration${NC}"
            SWAP_SIZE=""
        fi
    fi
    
    if [ -n "$SWAP_SIZE" ]; then
        # Create swap file
        echo -e "${GREEN}Creating swap file: ${SWAP_FILE}${NC}"
        fallocate -l "$SWAP_SIZE" "$SWAP_FILE"
        chmod 600 "$SWAP_FILE"
        mkswap "$SWAP_FILE"
        swapon "$SWAP_FILE"
        
        # Add to fstab if not already present
        if ! grep -q "$SWAP_FILE" /etc/fstab; then
            echo "${SWAP_FILE}  none  swap  sw 0  0" >> /etc/fstab
            echo -e "${GREEN}Added swap to /etc/fstab for persistence${NC}"
        fi
        
        echo -e "${GREEN}✓ Swap configured: $(swapon --show | grep "$SWAP_FILE" | awk '{print $3}')${NC}"
    fi
fi

# =============================================================================
# Set Power Mode
# =============================================================================
if [ "$SET_MAX_POWER" = true ]; then
    echo -e "${GREEN}Setting power mode to MAXN...${NC}"
    
    if command -v nvpmodel &> /dev/null; then
        # Mode 0 is typically MAXN (maximum performance)
        nvpmodel -m 0
        
        # Also maximize clock speeds
        if command -v jetson_clocks &> /dev/null; then
            jetson_clocks
            echo -e "${GREEN}✓ Clocks maximized with jetson_clocks${NC}"
        fi
        
        NEW_MODE=$(nvpmodel -q 2>/dev/null | head -1 | cut -d: -f2 | xargs)
        echo -e "${GREEN}✓ Power mode set to: ${NEW_MODE}${NC}"
    else
        echo -e "${YELLOW}nvpmodel not found - not a Jetson device?${NC}"
    fi
fi

# =============================================================================
# Desktop GUI Management
# =============================================================================
if [ "$DISABLE_GUI" = true ]; then
    echo -e "${GREEN}Disabling desktop GUI...${NC}"
    systemctl set-default multi-user.target
    echo -e "${GREEN}✓ Desktop GUI will be disabled on next boot${NC}"
    echo -e "${YELLOW}To disable immediately, run: sudo init 3${NC}"
    echo -e "${YELLOW}This will free ~800MB RAM (GNOME) or ~250MB (LXDE)${NC}"
fi

if [ "$ENABLE_GUI" = true ]; then
    echo -e "${GREEN}Enabling desktop GUI...${NC}"
    systemctl set-default graphical.target
    echo -e "${GREEN}✓ Desktop GUI will be enabled on next boot${NC}"
    echo -e "${YELLOW}To enable immediately, run: sudo init 5${NC}"
fi

# =============================================================================
# Summary
# =============================================================================
echo
echo -e "${GREEN}=============================================${NC}"
echo -e "${GREEN}  System setup complete!${NC}"
echo -e "${GREEN}=============================================${NC}"
echo
echo -e "${BLUE}Updated System Status:${NC}"
echo -e "  Memory: $(free -h | awk '/^Mem:/ {print $2}') total, $(free -h | awk '/^Mem:/ {print $7}') available"
echo -e "  Swap: $(free -h | awk '/^Swap:/ {print $2}') total"

if command -v nvpmodel &> /dev/null; then
    CURRENT_MODE=$(nvpmodel -q 2>/dev/null | head -1 | cut -d: -f2 | xargs)
    echo -e "  Power Mode: ${CURRENT_MODE}"
fi

echo
echo -e "Recommended next steps:"
echo -e "  1. Reboot if you changed power mode or GUI settings"
echo -e "  2. Run: ${BLUE}./setup-docker.sh${NC} to configure Docker"
echo -e "  3. Run: ${BLUE}docker-compose up -d${NC} to start services"
