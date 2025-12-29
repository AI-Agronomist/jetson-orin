# Jetson Orin Local AI Model System

<p align="center">
  <img src="https://developer.nvidia.com/blog/wp-content/uploads/2022/09/jetson-orin-module-lineup.jpg" alt="NVIDIA Jetson Orin" width="600">
</p>

A complete Docker-based infrastructure for running local Large Language Models (LLMs) on **NVIDIA Jetson Orin** devices. Optimized for edge AI deployment with full GPU acceleration.

## ✨ Features

- 🚀 **Ollama** - Production-ready LLM inference server optimized for Jetson
- 💬 **Open WebUI** - Modern, beautiful chat interface
- 🎯 **GPU Accelerated** - Full CUDA support for fast inference
- 📦 **Easy Setup** - Docker Compose for simple deployment
- 🔧 **System Optimization** - Scripts for memory, swap, and power management
- 📊 **Health Monitoring** - Real-time system and GPU status

## 📋 Requirements

| Component | Requirement |
|-----------|-------------|
| Device | Jetson AGX Orin, Orin NX, or Orin Nano |
| JetPack | 6.0+ (L4T R36.2.0 or higher) |
| CUDA | 12.6+ |
| Docker | 24.0+ with NVIDIA runtime |
| Storage | 32GB+ (NVME recommended for model storage) |

## 🚀 Quick Start

### 1. Clone the Repository

```bash
git clone <your-repo-url> jetson-orin
cd jetson-orin
```

### 2. Run System Setup (First Time Only)

```bash
# Configure Docker for NVIDIA runtime
sudo ./scripts/setup-docker.sh

# Optional: Relocate Docker to NVME storage
sudo ./scripts/setup-docker.sh --data-root /mnt/nvme/docker

# Configure swap and power mode
sudo ./scripts/setup-system.sh --swap 16G --max-power
```

### 3. Start the Services

```bash
# Copy environment file
cp .env.example .env

# Edit .env if you want to customize paths/ports
nano .env

# Start all services
docker-compose up -d
```

### 4. Download Models

```bash
# See recommended models for your device
./scripts/download-models.sh --recommended

# Download a specific model
./scripts/download-models.sh llama3.2:3b

# Or download all recommended models
./scripts/download-models.sh --download-recommended
```

### 5. Access the Interface

Open your browser and navigate to:
- **Web UI**: `http://<jetson-ip>:3000`
- **Ollama API**: `http://<jetson-ip>:11434`

## 📊 Model Recommendations

Choose models based on your Jetson Orin variant:

### Orin Nano (4-8GB)
| Model | Size | Use Case |
|-------|------|----------|
| `llama3.2:1b` | ~1.3GB | Fast general chat |
| `phi3:mini` | ~2.3GB | Reasoning, coding |
| `gemma2:2b` | ~1.6GB | General purpose |
| `qwen2.5:1.5b` | ~1.1GB | Multilingual |

### Orin NX (8-16GB)
| Model | Size | Use Case |
|-------|------|----------|
| `llama3.2:3b` | ~2GB | General chat |
| `mistral:7b-q4` | ~4.1GB | High quality chat |
| `codellama:7b-q4` | ~3.8GB | Code generation |
| `phi3:medium` | ~7.9GB | Advanced reasoning |

### AGX Orin (32-64GB)
| Model | Size | Use Case |
|-------|------|----------|
| `llama3.1:8b` | ~4.7GB | General purpose |
| `mistral:7b` | ~4.1GB | High quality |
| `codellama:13b` | ~7.4GB | Advanced coding |
| `llama3.2-vision:11b` | ~8GB | Vision + Language |

## 🔧 Configuration

### Environment Variables

Edit `.env` to customize:

```bash
# Model storage location (use NVME for best performance)
OLLAMA_MODELS_PATH=/mnt/nvme/models

# Service ports
OLLAMA_PORT=11434
WEBUI_PORT=3000
```

### Docker Compose Services

The system includes:

| Service | Description | Port |
|---------|-------------|------|
| `ollama` | LLM inference server | 11434 |
| `open-webui` | Chat interface | 3000 |

### Adding llama.cpp (Alternative)

Uncomment the `llama-cpp` service in `docker-compose.yml` for a lightweight alternative:

```yaml
llama-cpp:
  image: dustynv/llama_cpp:r36.4.0
  # ... configuration
```

## 📈 Performance Optimization

### Memory Management

```bash
# Add 16GB swap on NVME
sudo ./scripts/setup-system.sh --swap 16G --swap-path /mnt/nvme

# Disable desktop GUI to free ~800MB RAM
sudo ./scripts/setup-system.sh --disable-gui
```

### Power Management

```bash
# Set to maximum performance mode
sudo nvpmodel -m 0
sudo jetson_clocks
```

### Storage Optimization

For best performance, store models on NVME:

```bash
# Set model path in .env
OLLAMA_MODELS_PATH=/mnt/nvme/ollama/models
```

## 🏥 Health Monitoring

```bash
# Check system status
./scripts/health-check.sh

# Continuous monitoring
./scripts/health-check.sh --watch
```

Output includes:
- GPU utilization & temperature
- Memory usage
- Service status
- Loaded models
- Docker container status

## 🛠 Troubleshooting

### Ollama Won't Start

```bash
# Check Docker logs
docker logs ollama

# Verify NVIDIA runtime
docker info | grep "Default Runtime"

# Should output: nvidia
```

### Out of Memory Errors

1. Use quantized models (q4_0, q4_K_M)
2. Enable swap: `sudo ./scripts/setup-system.sh --swap 16G`
3. Disable desktop: `sudo init 3`
4. Reduce `OLLAMA_MAX_LOADED_MODELS` to 1

### Slow Inference

1. Check power mode: `sudo nvpmodel -q`
2. Set to MAXN: `sudo nvpmodel -m 0`
3. Run jetson_clocks: `sudo jetson_clocks`
4. Check GPU utilization: `nvidia-smi`

### Container Networking Issues

```bash
# Restart Docker
sudo systemctl restart docker

# Recreate network
docker-compose down
docker network prune
docker-compose up -d
```

## 📁 Project Structure

```
jetson-orin/
├── docker-compose.yml      # Docker services configuration
├── .env.example            # Environment variables template
├── config/
│   └── daemon.json         # Docker daemon configuration
├── scripts/
│   ├── setup-docker.sh     # Docker setup script
│   ├── setup-system.sh     # System optimization script
│   ├── download-models.sh  # Model download utility
│   └── health-check.sh     # Health monitoring script
├── data/                   # Created at runtime
│   └── ollama/
│       └── models/         # Downloaded models
└── README.md
```

## 🔗 Useful Links

- [NVIDIA Jetson AI Lab](https://jetson-ai-lab.com)
- [Jetson Containers](https://github.com/dusty-nv/jetson-containers)
- [Ollama Documentation](https://ollama.ai)
- [Open WebUI](https://github.com/open-webui/open-webui)

## 📄 License

MIT License - See LICENSE file for details.

---

<p align="center">
  Built for <strong>NVIDIA Jetson Orin</strong> 🚀
</p>
