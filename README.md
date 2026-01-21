# PDF to Speech

Convert PDF documents to high-quality MP3 audiobooks using local text-to-speech. Runs entirely offline with automatic voice quality selection based on available system resources.

![License](https://img.shields.io/badge/license-MIT-blue.svg)
![Platform](https://img.shields.io/badge/platform-Linux%20Debian-orange.svg)
![TTS](https://img.shields.io/badge/TTS-Piper-green.svg)

## Features

- **100% Offline**: No cloud services, complete privacy
- **Multi-Language**: French and English voices included
- **RAM-Aware**: Automatically selects voice quality based on available memory
- **Quality Fallback**: Gracefully degrades if requested quality unavailable
- **Large PDF Support**: Chunk-based processing for documents of any size
- **Auto Language Detection**: Detects French or English automatically
- **Smart Text Extraction**: Handles multi-column layouts, removes headers/footers
- **OCR Support**: Extract text from scanned PDFs (French + English)

## Voice Quality Levels

| Quality | RAM Required | Voices Available | Use Case |
|---------|--------------|------------------|----------|
| **Low** | ~2GB | All voices | Raspberry Pi, low-resource systems |
| **Medium** | ~8-10GB | fr-siwis, en-amy, en-ryan | Standard desktop/laptop |
| **High** | ~15GB+ | en-ryan only | High-end systems |

## Quick Start

### Installation

```bash
# Clone repository
git clone https://github.com/yourusername/pdf-to-speech.git
cd pdf-to-speech

# Run setup (as root)
sudo bash setup-pdf-to-speech.sh

# Convert a PDF
./pdf-to-speech.sh document.pdf
```

### Basic Usage

```bash
# Auto-detect language and quality
./pdf-to-speech.sh book.pdf

# Force French with medium quality
./pdf-to-speech.sh rapport.pdf --lang fr --quality medium

# Slower speech for language learning
./pdf-to-speech.sh textbook.pdf --speed 1.5

# Custom output file
./pdf-to-speech.sh document.pdf --output ~/audiobooks/my-book.mp3
```

## Why DietPi?

This project was developed on [DietPi](https://dietpi.com/), a lightweight Debian-based OS optimized for single-board computers. DietPi provides:

- **Minimal RAM footprint**: More memory available for TTS processing
- **Optimized for ARM**: Tested on Raspberry Pi 4/5, Odroid
- **Easy package management**: Quick dependency installation

### Compatibility

**Works on any Debian-based Linux:**

- ✅ Debian 11/12 (Bullseye/Bookworm)
- ✅ Ubuntu 22.04/24.04 LTS
- ✅ Raspberry Pi OS (64-bit)
- ✅ DietPi
- ✅ Linux Mint, Pop!_OS

For non-DietPi systems, the script works identically - just ensure you have sufficient RAM or swap configured.

## System Requirements

### Minimum
- **RAM**: 2GB (with 4GB swap)
- **Disk**: 5GB free space
- **CPU**: Any x86_64, ARM64, or ARMv7

### Recommended
- **RAM**: 8GB+
- **Disk**: 10GB free space
- **Swap**: Equal to RAM size

## Command Reference

```bash
./pdf-to-speech.sh <pdf-file> [options]

Options:
  --lang fr|en              Force language (auto-detected by default)
  --voice NAME              Voice name (fr-siwis, fr-gilles, en-amy, en-ryan)
  --quality low|medium|high Voice quality (auto-selected based on RAM)
  --speed 0.5-2.0           Speech speed (default: 1.2, higher = slower)
  --chunk-size N            Characters per chunk (default: 15000)
  --timeout N               Timeout per chunk in seconds (default: 600)
  --output FILE             Output MP3 path
  --keep-toc                Keep table of contents in output
  --debug                   Enable debug output
```

## Available Voices

| Voice | Language | Quality Levels | Description |
|-------|----------|----------------|-------------|
| `fr-siwis` | French | low, medium | Female, clear pronunciation |
| `fr-gilles` | French | low | Male, natural tone |
| `en-amy` | English | low, medium | Female, American accent |
| `en-ryan` | English | low, medium, high | Male, American accent |

## Output Filename Format

When no `--output` is specified, files are named automatically:

```
{basename}_{lang}_{voice}-{quality}_s{speed}.mp3

Examples:
  report_fr_fr-siwis-medium_s1.2.mp3
  book_en_en-ryan-high_s1.0.mp3
```

## Examples

### Convert a French Report
```bash
./pdf-to-speech.sh rapport-annuel.pdf
# Output: rapport-annuel_fr_fr-siwis-medium_s1.2.mp3
```

### High-Quality English Audiobook
```bash
./pdf-to-speech.sh novel.pdf --quality high --speed 1.0
# Output: novel_en_en-ryan-high_s1.0.mp3
```

### Language Learning (Slow Speed)
```bash
./pdf-to-speech.sh french-textbook.pdf --lang fr --speed 1.8
```

### Process Large Technical Document
```bash
./pdf-to-speech.sh technical-manual.pdf --chunk-size 10000 --timeout 900
```

## Architecture

```
┌─────────────────────────────────────────────────┐
│                PDF to Speech                     │
├─────────────────────────────────────────────────┤
│  ┌──────────┐   ┌──────────┐   ┌──────────┐    │
│  │   PDF    │ → │   Text   │ → │  Piper   │    │
│  │ Extract  │   │ Process  │   │   TTS    │    │
│  └──────────┘   └──────────┘   └──────────┘    │
│       │              │              │           │
│       ▼              ▼              ▼           │
│  pdfplumber     langdetect      Piper ONNX     │
│  PyMuPDF        chunking        voices         │
│  tesseract                                      │
├─────────────────────────────────────────────────┤
│  ┌──────────────────────────────────────────┐  │
│  │              FFmpeg                       │  │
│  │         WAV → MP3 encoding               │  │
│  └──────────────────────────────────────────┘  │
└─────────────────────────────────────────────────┘
```

## How It Works

1. **PDF Extraction**: Uses pdfplumber/PyMuPDF to extract text, with OCR fallback for scanned documents
2. **Text Processing**: Removes page numbers, headers/footers, handles hyphenation
3. **Language Detection**: Analyzes text sample to detect French or English
4. **Quality Selection**: Checks available RAM+swap, selects appropriate voice quality
5. **Chunking**: Splits large documents into processable chunks (default 15,000 chars)
6. **TTS Generation**: Piper converts each chunk to WAV audio
7. **Encoding**: FFmpeg converts WAV chunks to MP3
8. **Concatenation**: Merges all chunks into final MP3

## Troubleshooting

### Out of Memory

```bash
# Check current memory
free -h

# Add more swap
sudo fallocate -l 8G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

### Voice Not Found

```bash
# List installed voices
ls tts/voices/*.onnx

# The script auto-falls back to lower quality if requested quality unavailable
# e.g., --quality high will try: high → medium → low
```

### Poor Text Extraction

```bash
# For scanned PDFs, ensure OCR is installed
sudo apt install tesseract-ocr tesseract-ocr-fra

# Use debug mode to see extraction details
./pdf-to-speech.sh document.pdf --debug
```

### Slow Processing

- Use `--quality low` for faster processing
- Reduce chunk size: `--chunk-size 10000`
- Ensure using disk-based temp (not tmpfs)

## Project Structure

```
pdf-to-speech/
├── setup-pdf-to-speech.sh    # Installation script
├── pdf-to-speech.sh          # Main conversion script (generated)
├── lib/
│   └── pdf_extract.py        # PDF text extraction module
├── tts/
│   ├── piper/                # Piper TTS binary
│   ├── voices/               # Downloaded voice models
│   └── output/               # Default output directory
└── tmp/                      # Disk-based temp directory
```

## Dependencies

Installed automatically by setup script:

| Package | Purpose |
|---------|---------|
| `poppler-utils` | PDF processing |
| `ffmpeg` | Audio encoding |
| `tesseract-ocr` | OCR for scanned PDFs |
| `tesseract-ocr-fra` | French OCR language |
| `pdfplumber` | Python PDF extraction |
| `pymupdf` | Alternative PDF extraction |
| `langdetect` | Language detection |

## License

MIT License - See [LICENSE](LICENSE) for details.

## Credits

- [Piper TTS](https://github.com/rhasspy/piper) - Fast, local neural text-to-speech
- [Piper Voices](https://huggingface.co/rhasspy/piper-voices) - Pre-trained voice models
- [pdfplumber](https://github.com/jsvine/pdfplumber) - PDF text extraction
- [FFmpeg](https://ffmpeg.org/) - Audio processing

## Related Projects

- [RAG System](https://github.com/yourusername/rag-system) - Private document intelligence with local LLMs
