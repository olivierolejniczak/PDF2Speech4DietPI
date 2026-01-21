# Installation Guide

## Table of Contents

- [Quick Install](#quick-install)
- [DietPi Installation](#dietpi-installation)
- [Debian/Ubuntu Installation](#debianubuntu-installation)
- [Raspberry Pi Installation](#raspberry-pi-installation)
- [Manual Installation](#manual-installation)
- [Verification](#verification)
- [Troubleshooting](#troubleshooting)

---

## Quick Install

```bash
git clone https://github.com/yourusername/pdf-to-speech.git
cd pdf-to-speech
sudo bash setup-pdf-to-speech.sh
```

The setup script handles everything:
- System detection (RAM, swap, architecture)
- Swap configuration if needed
- Dependency installation
- Piper TTS download
- Voice model downloads
- Script generation

---

## DietPi Installation

DietPi provides the most optimized environment for this project.

### Prerequisites

Ensure you have a recent DietPi installation (Bookworm/Trixie based).

### Steps

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Clone repository
cd /home/dietpi
git clone https://github.com/yourusername/pdf-to-speech.git
cd pdf-to-speech

# Run setup
sudo bash setup-pdf-to-speech.sh

# Test
./pdf-to-speech.sh /path/to/test.pdf
```

---

## Debian/Ubuntu Installation

### Prerequisites

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install git if not present
sudo apt install -y git
```

### Steps

```bash
# Clone repository
cd /opt
sudo git clone https://github.com/yourusername/pdf-to-speech.git
cd pdf-to-speech

# Run setup
sudo bash setup-pdf-to-speech.sh

# Test
./pdf-to-speech.sh /path/to/test.pdf
```

---

## Raspberry Pi Installation

### Requirements

- **Raspberry Pi 4/5** with 4GB+ RAM recommended
- **64-bit OS** required for best performance
- **SD Card** or SSD with 10GB+ free space

### Memory Configuration

For Raspberry Pi with 4GB RAM:

```bash
# The setup script configures swap automatically, but you can pre-configure:

# Option 1: Increase dphys-swapfile (Raspberry Pi OS)
sudo nano /etc/dphys-swapfile
# Set: CONF_SWAPSIZE=4096

sudo systemctl restart dphys-swapfile

# Option 2: Create manual swapfile
sudo fallocate -l 4G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

### Installation

```bash
cd ~
git clone https://github.com/yourusername/pdf-to-speech.git
cd pdf-to-speech
sudo bash setup-pdf-to-speech.sh
```

---

## Manual Installation

If you prefer manual control:

### 1. Install Dependencies

```bash
sudo apt update
sudo apt install -y poppler-utils ffmpeg wget curl python3-pip tesseract-ocr tesseract-ocr-fra

pip3 install langdetect pdfplumber pymupdf --break-system-packages
```

### 2. Download Piper TTS

```bash
mkdir -p ~/pdf-to-speech/tts/piper

# Detect architecture
ARCH=$(uname -m)
case $ARCH in
    x86_64) PIPER_FILE="piper_linux_x86_64.tar.gz" ;;
    aarch64) PIPER_FILE="piper_linux_aarch64.tar.gz" ;;
    armv7l) PIPER_FILE="piper_linux_armv7l.tar.gz" ;;
esac

# Download
curl -L -o /tmp/piper.tar.gz \
    "https://github.com/rhasspy/piper/releases/download/2023.11.14-2/$PIPER_FILE"

tar -xzf /tmp/piper.tar.gz -C ~/pdf-to-speech/tts/
chmod +x ~/pdf-to-speech/tts/piper/piper
```

### 3. Download Voice Models

```bash
mkdir -p ~/pdf-to-speech/tts/voices
cd ~/pdf-to-speech/tts/voices

# French voice (low quality - works on all systems)
curl -L -o fr-siwis-low.onnx \
    "https://huggingface.co/rhasspy/piper-voices/resolve/v1.0.0/fr/fr_FR/siwis/low/fr_FR-siwis-low.onnx"
curl -L -o fr-siwis-low.onnx.json \
    "https://huggingface.co/rhasspy/piper-voices/resolve/v1.0.0/fr/fr_FR/siwis/low/fr_FR-siwis-low.onnx.json"

# English voice (low quality)
curl -L -o en-amy-low.onnx \
    "https://huggingface.co/rhasspy/piper-voices/resolve/v1.0.0/en/en_US/amy/low/en_US-amy-low.onnx"
curl -L -o en-amy-low.onnx.json \
    "https://huggingface.co/rhasspy/piper-voices/resolve/v1.0.0/en/en_US/amy/low/en_US-amy-low.onnx.json"
```

### 4. Run Setup Script

Even after manual installation, run the setup to generate the conversion script:

```bash
cd ~/pdf-to-speech
sudo bash setup-pdf-to-speech.sh
```

---

## Verification

### Check Installation

```bash
# Verify Piper
./tts/piper/piper --help

# Verify Python dependencies
python3 -c "import pdfplumber; print('pdfplumber OK')"
python3 -c "import langdetect; print('langdetect OK')"
python3 -c "import fitz; print('PyMuPDF OK')"

# List installed voices
ls -la tts/voices/*.onnx
```

### Test Conversion

Create a simple test:

```bash
# Create test PDF
echo "This is a test document for PDF to Speech conversion." | \
    enscript -B -o - | ps2pdf - test.pdf

# Convert
./pdf-to-speech.sh test.pdf

# Play result (if audio player available)
mpv tts/output/test_en_en-amy-*.mp3
```

---

## Troubleshooting

### "Piper not found"

```bash
# Re-download Piper
rm -rf tts/piper
sudo bash setup-pdf-to-speech.sh
```

### "Voice not found"

```bash
# List available voices
ls tts/voices/

# The script automatically falls back to lower quality
# If high requested but unavailable: high → medium → low
```

### Out of Memory (OOM)

```bash
# Check memory
free -h

# Add swap if needed
sudo fallocate -l 4G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile

# Use low quality
./pdf-to-speech.sh document.pdf --quality low
```

### Poor Text Extraction

```bash
# For scanned PDFs, install OCR
sudo apt install tesseract-ocr tesseract-ocr-fra

# Enable debug mode
./pdf-to-speech.sh document.pdf --debug
```

### Permission Denied

```bash
chmod +x pdf-to-speech.sh
chmod +x tts/piper/piper
```

### FFmpeg Errors

```bash
# Reinstall FFmpeg
sudo apt install --reinstall ffmpeg

# Check FFmpeg
ffmpeg -version
```

---

## Uninstallation

```bash
# Remove project directory
rm -rf ~/pdf-to-speech

# Optional: Remove Python packages
pip3 uninstall langdetect pdfplumber pymupdf

# Optional: Remove system packages (be careful!)
# sudo apt remove poppler-utils tesseract-ocr
```

---

## Next Steps

- Read the [README](README.md) for usage examples
- Check available voices and quality levels
- Process your first PDF document
