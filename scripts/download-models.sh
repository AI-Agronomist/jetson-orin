#!/bin/bash
# =============================================================================
# Model Download Script for Jetson Orin
# =============================================================================
# Downloads and manages AI models optimized for Jetson Orin
#
# Usage: ./download-models.sh [model_name|--list|--recommended]
#
# Examples:
#   ./download-models.sh llama3.2:3b
#   ./download-models.sh --recommended
#   ./download-models.sh --list
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Ollama API endpoint
OLLAMA_HOST="${OLLAMA_HOST:-localhost}"
OLLAMA_PORT="${OLLAMA_PORT:-11434}"
OLLAMA_URL="http://${OLLAMA_HOST}:${OLLAMA_PORT}"

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# Model Recommendations by Jetson Orin Variant
# =============================================================================
# Based on available GPU memory

# Small models (Orin Nano 4-8GB)
MODELS_SMALL=(
    "llama3.2:1b"
    "phi3:mini"
    "gemma2:2b"
    "qwen2.5:1.5b"
    "tinyllama:1.1b"
)

# Medium models (Orin NX 8-16GB)
MODELS_MEDIUM=(
    "llama3.2:3b"
    "phi3:medium"
    "mistral:7b-instruct-q4_0"
    "codellama:7b-code-q4_0"
    "gemma2:9b-instruct-q4_0"
)

# Large models (AGX Orin 32-64GB)
MODELS_LARGE=(
    "llama3.1:8b"
    "mistral:7b"
    "codellama:13b"
    "deepseek-coder:6.7b"
    "llama3.2-vision:11b"
)

# Function to check Ollama connectivity
check_ollama() {
    if ! curl -s "${OLLAMA_URL}/api/tags" > /dev/null 2>&1; then
        echo -e "${RED}Error: Cannot connect to Ollama at ${OLLAMA_URL}${NC}"
        echo -e "${YELLOW}Make sure Ollama is running: docker-compose up -d${NC}"
        exit 1
    fi
}

# Function to get available GPU memory
get_gpu_memory() {
    if command -v nvidia-smi &> /dev/null; then
        nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -1
    else
        echo "0"
    fi
}

# Function to determine Orin variant
get_orin_variant() {
    GPU_MEM=$(get_gpu_memory)
    
    if [ "$GPU_MEM" -ge 50000 ]; then
        echo "agx-orin-64gb"
    elif [ "$GPU_MEM" -ge 25000 ]; then
        echo "agx-orin-32gb"
    elif [ "$GPU_MEM" -ge 12000 ]; then
        echo "orin-nx-16gb"
    elif [ "$GPU_MEM" -ge 6000 ]; then
        echo "orin-nx-8gb"
    elif [ "$GPU_MEM" -ge 3000 ]; then
        echo "orin-nano-8gb"
    else
        echo "orin-nano-4gb"
    fi
}

# Function to list installed models
list_models() {
    echo -e "${BLUE}Installed Models:${NC}"
    echo
    
    MODELS=$(curl -s "${OLLAMA_URL}/api/tags" | grep -o '"name":"[^"]*"' | cut -d'"' -f4)
    
    if [ -z "$MODELS" ]; then
        echo -e "${YELLOW}No models installed yet${NC}"
    else
        echo "$MODELS" | while read -r model; do
            echo -e "  ${GREEN}✓${NC} $model"
        done
    fi
}

# Function to download a model
download_model() {
    local model=$1
    
    echo -e "${GREEN}Downloading: ${model}${NC}"
    echo -e "${YELLOW}This may take a while depending on model size...${NC}"
    echo
    
    # Use Ollama API to pull model
    curl -X POST "${OLLAMA_URL}/api/pull" \
        -H "Content-Type: application/json" \
        -d "{\"name\": \"${model}\"}" \
        --no-buffer 2>/dev/null | while read -r line; do
        # Parse progress from JSON response
        STATUS=$(echo "$line" | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
        COMPLETED=$(echo "$line" | grep -o '"completed":[0-9]*' | cut -d':' -f2)
        TOTAL=$(echo "$line" | grep -o '"total":[0-9]*' | cut -d':' -f2)
        
        if [ -n "$COMPLETED" ] && [ -n "$TOTAL" ] && [ "$TOTAL" -gt 0 ]; then
            PERCENT=$((COMPLETED * 100 / TOTAL))
            printf "\r  ${CYAN}%s${NC} - %d%%" "$STATUS" "$PERCENT"
        elif [ -n "$STATUS" ]; then
            printf "\r  ${CYAN}%s${NC}                    " "$STATUS"
        fi
    done
    
    echo
    echo -e "${GREEN}✓ Model ${model} ready!${NC}"
}

# Function to show recommended models
show_recommended() {
    VARIANT=$(get_orin_variant)
    GPU_MEM=$(get_gpu_memory)
    
    echo -e "${BLUE}=============================================${NC}"
    echo -e "${BLUE}  Recommended Models for Your Jetson${NC}"
    echo -e "${BLUE}=============================================${NC}"
    echo
    echo -e "Detected: ${GREEN}${VARIANT}${NC} (${GPU_MEM}MB GPU memory)"
    echo
    
    case $VARIANT in
        orin-nano-4gb|orin-nano-8gb)
            echo -e "${YELLOW}Recommended models (small, fast):${NC}"
            for model in "${MODELS_SMALL[@]}"; do
                echo -e "  • $model"
            done
            ;;
        orin-nx-8gb|orin-nx-16gb)
            echo -e "${YELLOW}Recommended models (balanced):${NC}"
            for model in "${MODELS_MEDIUM[@]}"; do
                echo -e "  • $model"
            done
            ;;
        agx-orin-32gb|agx-orin-64gb)
            echo -e "${YELLOW}Recommended models (high performance):${NC}"
            for model in "${MODELS_LARGE[@]}"; do
                echo -e "  • $model"
            done
            ;;
    esac
    
    echo
    echo -e "To download a model, run:"
    echo -e "  ${BLUE}./download-models.sh <model_name>${NC}"
    echo
    echo -e "Or download all recommended models:"
    echo -e "  ${BLUE}./download-models.sh --download-recommended${NC}"
}

# Function to download all recommended models
download_recommended() {
    VARIANT=$(get_orin_variant)
    
    echo -e "${GREEN}Downloading recommended models for ${VARIANT}...${NC}"
    echo
    
    case $VARIANT in
        orin-nano-4gb|orin-nano-8gb)
            MODELS=("${MODELS_SMALL[@]}")
            ;;
        orin-nx-8gb|orin-nx-16gb)
            MODELS=("${MODELS_MEDIUM[@]}")
            ;;
        agx-orin-32gb|agx-orin-64gb)
            MODELS=("${MODELS_LARGE[@]}")
            ;;
    esac
    
    for model in "${MODELS[@]}"; do
        download_model "$model"
        echo
    done
    
    echo -e "${GREEN}All recommended models downloaded!${NC}"
}

# Function to show usage
show_usage() {
    echo -e "${BLUE}Jetson Orin Model Download Utility${NC}"
    echo
    echo "Usage: $0 [option|model_name]"
    echo
    echo "Options:"
    echo "  --list                  List installed models"
    echo "  --recommended           Show recommended models for your device"
    echo "  --download-recommended  Download all recommended models"
    echo "  --help                  Show this help message"
    echo
    echo "Examples:"
    echo "  $0 llama3.2:3b         Download Llama 3.2 3B model"
    echo "  $0 --recommended       Show model recommendations"
}

# =============================================================================
# Main
# =============================================================================

case "${1:-}" in
    --help|-h)
        show_usage
        ;;
    --list)
        check_ollama
        list_models
        ;;
    --recommended)
        show_recommended
        ;;
    --download-recommended)
        check_ollama
        download_recommended
        ;;
    "")
        show_usage
        ;;
    *)
        check_ollama
        download_model "$1"
        ;;
esac
