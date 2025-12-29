#!/bin/bash
# =============================================================================
# Health Check Script for Jetson Orin AI Services
# =============================================================================
# Monitors system health, GPU status, and service availability
#
# Usage: ./health-check.sh [--watch]
#
# Options:
#   --watch    Continuously monitor (refresh every 5 seconds)
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Service endpoints
OLLAMA_URL="${OLLAMA_URL:-http://localhost:11434}"
WEBUI_URL="${WEBUI_URL:-http://localhost:3000}"

# Function to check service health
check_service() {
    local name=$1
    local url=$2
    local endpoint=${3:-""}
    
    if curl -s -o /dev/null -w "%{http_code}" "${url}${endpoint}" | grep -q "200\|302"; then
        echo -e "  ${GREEN}✓${NC} ${name}: ${GREEN}Online${NC}"
        return 0
    else
        echo -e "  ${RED}✗${NC} ${name}: ${RED}Offline${NC}"
        return 1
    fi
}

# Function to get GPU info
get_gpu_info() {
    if command -v nvidia-smi &> /dev/null; then
        # Get GPU utilization, memory, temperature
        GPU_UTIL=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -1)
        GPU_MEM_USED=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>/dev/null | head -1)
        GPU_MEM_TOTAL=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -1)
        GPU_TEMP=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null | head -1)
        GPU_POWER=$(nvidia-smi --query-gpu=power.draw --format=csv,noheader,nounits 2>/dev/null | head -1)
        
        if [ -n "$GPU_MEM_TOTAL" ] && [ "$GPU_MEM_TOTAL" -gt 0 ]; then
            GPU_MEM_PERCENT=$((GPU_MEM_USED * 100 / GPU_MEM_TOTAL))
        else
            GPU_MEM_PERCENT=0
        fi
        
        echo "GPU_UTIL=${GPU_UTIL:-0}"
        echo "GPU_MEM_USED=${GPU_MEM_USED:-0}"
        echo "GPU_MEM_TOTAL=${GPU_MEM_TOTAL:-0}"
        echo "GPU_MEM_PERCENT=${GPU_MEM_PERCENT}"
        echo "GPU_TEMP=${GPU_TEMP:-0}"
        echo "GPU_POWER=${GPU_POWER:-0}"
    else
        echo "GPU_UTIL=N/A"
        echo "GPU_MEM_USED=N/A"
        echo "GPU_MEM_TOTAL=N/A"
        echo "GPU_MEM_PERCENT=0"
        echo "GPU_TEMP=N/A"
        echo "GPU_POWER=N/A"
    fi
}

# Function to get system info
get_system_info() {
    # CPU usage
    CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
    
    # Memory
    MEM_TOTAL=$(free -m | awk '/^Mem:/ {print $2}')
    MEM_USED=$(free -m | awk '/^Mem:/ {print $3}')
    MEM_PERCENT=$((MEM_USED * 100 / MEM_TOTAL))
    
    # Swap
    SWAP_TOTAL=$(free -m | awk '/^Swap:/ {print $2}')
    SWAP_USED=$(free -m | awk '/^Swap:/ {print $3}')
    if [ "$SWAP_TOTAL" -gt 0 ]; then
        SWAP_PERCENT=$((SWAP_USED * 100 / SWAP_TOTAL))
    else
        SWAP_PERCENT=0
    fi
    
    # Disk
    DISK_USAGE=$(df -h / | awk 'NR==2 {print $5}' | tr -d '%')
    
    echo "CPU_USAGE=${CPU_USAGE:-0}"
    echo "MEM_TOTAL=${MEM_TOTAL}"
    echo "MEM_USED=${MEM_USED}"
    echo "MEM_PERCENT=${MEM_PERCENT}"
    echo "SWAP_TOTAL=${SWAP_TOTAL}"
    echo "SWAP_USED=${SWAP_USED}"
    echo "SWAP_PERCENT=${SWAP_PERCENT}"
    echo "DISK_USAGE=${DISK_USAGE}"
}

# Function to color percentage
color_percent() {
    local value=$1
    local threshold_warn=${2:-70}
    local threshold_crit=${3:-90}
    
    if [ "$value" -ge "$threshold_crit" ]; then
        echo -e "${RED}${value}%${NC}"
    elif [ "$value" -ge "$threshold_warn" ]; then
        echo -e "${YELLOW}${value}%${NC}"
    else
        echo -e "${GREEN}${value}%${NC}"
    fi
}

# Function to color temperature
color_temp() {
    local value=$1
    
    if [ "$value" == "N/A" ]; then
        echo -e "${CYAN}N/A${NC}"
    elif [ "$value" -ge 80 ]; then
        echo -e "${RED}${value}°C${NC}"
    elif [ "$value" -ge 65 ]; then
        echo -e "${YELLOW}${value}°C${NC}"
    else
        echo -e "${GREEN}${value}°C${NC}"
    fi
}

# Function to get loaded models
get_loaded_models() {
    MODELS=$(curl -s "${OLLAMA_URL}/api/tags" 2>/dev/null | grep -o '"name":"[^"]*"' | cut -d'"' -f4)
    echo "$MODELS"
}

# Function to display health status
display_health() {
    clear
    
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║          ${CYAN}Jetson Orin AI System Health Monitor${BLUE}              ║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════════════════════════╝${NC}"
    echo
    
    # Get all info
    eval "$(get_gpu_info)"
    eval "$(get_system_info)"
    
    # Services
    echo -e "${BLUE}Services:${NC}"
    check_service "Ollama API" "$OLLAMA_URL" "/api/tags" || true
    check_service "Open WebUI" "$WEBUI_URL" "" || true
    echo
    
    # GPU Status
    echo -e "${BLUE}GPU Status:${NC}"
    echo -e "  Utilization: $(color_percent ${GPU_UTIL:-0})"
    echo -e "  Memory:      ${GPU_MEM_USED:-0}MB / ${GPU_MEM_TOTAL:-0}MB ($(color_percent ${GPU_MEM_PERCENT:-0}))"
    echo -e "  Temperature: $(color_temp ${GPU_TEMP:-0})"
    echo -e "  Power:       ${GPU_POWER:-N/A}W"
    echo
    
    # System Status
    echo -e "${BLUE}System Status:${NC}"
    echo -e "  CPU Usage:   $(color_percent ${CPU_USAGE%.*})"
    echo -e "  Memory:      ${MEM_USED}MB / ${MEM_TOTAL}MB ($(color_percent $MEM_PERCENT))"
    echo -e "  Swap:        ${SWAP_USED}MB / ${SWAP_TOTAL}MB ($(color_percent $SWAP_PERCENT))"
    echo -e "  Disk:        $(color_percent $DISK_USAGE)"
    echo
    
    # Loaded Models
    echo -e "${BLUE}Available Models:${NC}"
    MODELS=$(get_loaded_models)
    if [ -n "$MODELS" ]; then
        echo "$MODELS" | while read -r model; do
            echo -e "  ${GREEN}•${NC} $model"
        done
    else
        echo -e "  ${YELLOW}No models loaded${NC}"
    fi
    echo
    
    # Docker containers
    echo -e "${BLUE}Docker Containers:${NC}"
    docker ps --format "  {{.Names}}: {{.Status}}" 2>/dev/null || echo "  Docker not available"
    echo
    
    # Timestamp
    echo -e "${CYAN}Last updated: $(date '+%Y-%m-%d %H:%M:%S')${NC}"
}

# Main
case "${1:-}" in
    --watch|-w)
        while true; do
            display_health
            echo -e "\n${YELLOW}Press Ctrl+C to exit...${NC}"
            sleep 5
        done
        ;;
    --help|-h)
        echo "Usage: $0 [--watch]"
        echo
        echo "Options:"
        echo "  --watch, -w    Continuously monitor (refresh every 5 seconds)"
        echo "  --help, -h     Show this help message"
        ;;
    *)
        display_health
        ;;
esac
