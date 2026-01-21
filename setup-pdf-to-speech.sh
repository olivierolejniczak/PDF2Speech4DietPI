#!/bin/bash
# setup-pdf-to-speech.sh
# PDF to Speech - Complete Edition
# Auto-selects voice quality based on available RAM
# Downloads all quality levels (low, medium, high)
# Includes swap setup and disk-based temp
# Optimized for DietPi / low-resource systems

set -e

log_ok() { echo -e "\033[1;32m[OK]\033[0m $1"; }
log_err() { echo -e "\033[1;31m[ERROR]\033[0m $1" >&2; }
log_info() { echo -e "\033[1;34m[INFO]\033[0m $1"; }
log_warn() { echo -e "\033[1;33m[WARN]\033[0m $1"; }

PROJECT_DIR="${1:-$(pwd)}"
PIPER_DIR="$PROJECT_DIR/tts/piper"
VOICES_DIR="$PROJECT_DIR/tts/voices"
OUTPUT_DIR="$PROJECT_DIR/tts/output"
TMP_DIR="$PROJECT_DIR/tmp"

echo "============================================"
echo " PDF to Speech - Complete Edition"
echo " RAM-Aware Voice Selection"
echo " Fixed Filename Generation"
echo " All Quality Levels Available"
echo "============================================"
echo ""

mkdir -p "$PROJECT_DIR/tts"/{piper,voices,output} "$PROJECT_DIR/lib" "$TMP_DIR"
cd "$PROJECT_DIR"

# ============================================================================
# System Detection & Prerequisites
# ============================================================================
echo "=== System Detection ==="

# Detect RAM
RAM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
RAM_GB=$((RAM_KB / 1024 / 1024))
RAM_MB=$((RAM_KB / 1024))
echo "RAM: ${RAM_MB}MB (${RAM_GB}GB)"

# Detect current swap
SWAP_KB=$(grep SwapTotal /proc/meminfo | awk '{print $2}')
SWAP_GB=$((SWAP_KB / 1024 / 1024))
echo "Swap: ${SWAP_GB}GB"

# Calculate total available memory
TOTAL_MEM_GB=$((RAM_GB + SWAP_GB))
echo "Total memory: ${TOTAL_MEM_GB}GB"

# Determine voice quality based on total memory
# - low: ~2GB needed (safe for <16GB total)
# - medium: ~8GB needed, can spike to 10GB (safe for 16-32GB total)
# - high: ~15GB+ needed (safe for 32GB+ total)
if [ "$TOTAL_MEM_GB" -ge 32 ]; then
    VOICE_QUALITY="high"
    log_info "Voice quality: HIGH (${TOTAL_MEM_GB}GB available)"
elif [ "$TOTAL_MEM_GB" -ge 16 ]; then
    VOICE_QUALITY="medium"
    log_info "Voice quality: MEDIUM (${TOTAL_MEM_GB}GB available)"
else
    VOICE_QUALITY="low"
    log_info "Voice quality: LOW (${TOTAL_MEM_GB}GB available, need 16GB+ for medium, 32GB+ for high)"
fi

# ============================================================================
# Swap Setup (minimum 4GB, ideally RAM size)
# ============================================================================
echo ""
echo "=== Swap Configuration ==="

# Calculate recommended swap (equal to RAM, minimum 4GB)
RECOMMENDED_SWAP_GB=$RAM_GB
[ "$RECOMMENDED_SWAP_GB" -lt 4 ] && RECOMMENDED_SWAP_GB=4

if [ "$SWAP_GB" -lt "$RECOMMENDED_SWAP_GB" ]; then
    log_info "Creating ${RECOMMENDED_SWAP_GB}GB swap file..."
    
    # Disable existing swap if any
    swapoff -a 2>/dev/null || true
    
    # Remove old swapfile if exists
    rm -f /swapfile
    
    # Create new swap
    if ! fallocate -l ${RECOMMENDED_SWAP_GB}G /swapfile 2>/dev/null; then
        dd if=/dev/zero of=/swapfile bs=1M count=$((RECOMMENDED_SWAP_GB * 1024)) status=progress
    fi
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    
    # Make permanent (remove old entry first)
    sed -i '/swapfile/d' /etc/fstab
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
    
    # Recalculate
    SWAP_KB=$(grep SwapTotal /proc/meminfo | awk '{print $2}')
    SWAP_GB=$((SWAP_KB / 1024 / 1024))
    TOTAL_MEM_GB=$((RAM_GB + SWAP_GB))
    log_ok "Swap enabled: ${SWAP_GB}GB (total memory now: ${TOTAL_MEM_GB}GB)"
else
    log_ok "Swap OK: ${SWAP_GB}GB"
fi

# ============================================================================
# Disk-based Temp Directory
# ============================================================================
echo ""
echo "=== Temp Directory ==="
mkdir -p "$TMP_DIR"
# Ensure we're not using tmpfs
if mount | grep -q "on $TMP_DIR type tmpfs"; then
    log_warn "$TMP_DIR is on tmpfs, remounting on disk..."
    umount "$TMP_DIR" 2>/dev/null || true
fi
log_ok "Disk-based temp: $TMP_DIR"

# Check disk space
DISK_AVAIL=$(df -BG "$TMP_DIR" | tail -1 | awk '{print $4}' | tr -d 'G')
if [ "$DISK_AVAIL" -lt 10 ]; then
    log_warn "Low disk space: ${DISK_AVAIL}GB available (recommend 10GB+)"
else
    log_ok "Disk space: ${DISK_AVAIL}GB available"
fi

# ============================================================================
# Dependencies
# ============================================================================
echo ""
echo "=== Dependencies ==="

apt-get update -qq
apt-get install -y -qq poppler-utils ffmpeg wget curl python3-pip tesseract-ocr tesseract-ocr-fra 2>/dev/null || true

pip3 install langdetect pdfplumber pymupdf --break-system-packages -q 2>/dev/null || \
pip3 install langdetect pdfplumber pymupdf -q || true
log_ok "Core packages"

# ============================================================================
# Piper TTS
# ============================================================================
echo ""
echo "=== Piper TTS ==="

ARCH=$(uname -m)
case $ARCH in
    x86_64) PIPER_FILE="piper_linux_x86_64.tar.gz" ;;
    aarch64|arm64) PIPER_FILE="piper_linux_aarch64.tar.gz" ;;
    armv7l) PIPER_FILE="piper_linux_armv7l.tar.gz" ;;
    *) log_err "Unsupported: $ARCH"; exit 1 ;;
esac

PIPER_VERSION="2023.11.14-2"
PIPER_URL="https://github.com/rhasspy/piper/releases/download/${PIPER_VERSION}/${PIPER_FILE}"

if [ ! -f "$PIPER_DIR/piper" ]; then
    log_info "Downloading Piper..."
    curl -fSL --progress-bar -o /tmp/piper.tar.gz "$PIPER_URL" || \
    curl -fSL --progress-bar -o /tmp/piper.tar.gz \
        "https://sourceforge.net/projects/piper-tts.mirror/files/${PIPER_VERSION}/${PIPER_FILE}/download"
    tar -xzf /tmp/piper.tar.gz -C "$PROJECT_DIR/tts/"
    rm -f /tmp/piper.tar.gz
    chmod +x "$PIPER_DIR/piper"
fi
[ -x "$PIPER_DIR/piper" ] && log_ok "Piper TTS" || { log_err "Piper"; exit 1; }

# ============================================================================
# Voices (all quality levels)
# ============================================================================
echo ""
echo "=== Voices (downloading all quality levels) ==="
VOICE_BASE="https://huggingface.co/rhasspy/piper-voices/resolve/v1.0.0"

download_voice() {
    local lang="$1" region="$2" name="$3" quality="$4" alias="$5"
    local path="${lang}/${lang}_${region}/${name}/${quality}/${lang}_${region}-${name}-${quality}"
    local filename="${alias:-${lang}-${name}-${quality}}"
    
    [ -f "$VOICES_DIR/${filename}.onnx" ] && { log_ok "$filename (cached)"; return 0; }
    log_info "Downloading $filename..."
    if curl -fSL --progress-bar -o "$VOICES_DIR/${filename}.onnx" "$VOICE_BASE/$path.onnx" && \
       curl -fsSL -o "$VOICES_DIR/${filename}.onnx.json" "$VOICE_BASE/$path.onnx.json"; then
        log_ok "$filename"
    else
        log_warn "$filename failed"
        rm -f "$VOICES_DIR/${filename}.onnx"*
    fi
}

# Download voices - download available quality levels
# Note: Not all voices have 'high' quality available
# fr-siwis: low, medium
# fr-gilles: low only
# en-amy: low, medium
# en-ryan: low, medium, high

# French voices
download_voice "fr" "FR" "siwis" "low" "fr-siwis-low"
download_voice "fr" "FR" "siwis" "medium" "fr-siwis-medium"
download_voice "fr" "FR" "gilles" "low" "fr-gilles-low"

# English voices
download_voice "en" "US" "amy" "low" "en-amy-low"
download_voice "en" "US" "amy" "medium" "en-amy-medium"
download_voice "en" "US" "ryan" "low" "en-ryan-low"
download_voice "en" "US" "ryan" "medium" "en-ryan-medium"
download_voice "en" "US" "ryan" "high" "en-ryan-high"

# ============================================================================
# PDF Extractor
# ============================================================================
log_info "Creating PDF extractor..."
cat > "$PROJECT_DIR/lib/pdf_extract.py" << 'EOFPY'
#!/usr/bin/env python3
"""PDF Text Extractor for TTS - Lite Edition"""
import os, re, sys

class Config:
    skip_toc = True
    remove_page_numbers = True
    debug = False

def should_join(prev, next_l):
    if not prev or not next_l: return False
    if prev.rstrip().endswith("-"): return True
    if prev[-1] not in ".!?;:»\")" and next_l[0].islower(): return True
    cont = ["and","or","but","that","the","et","ou","mais","que","le","la","les","de","du"]
    if prev[-1] not in ".!?;" and next_l.split()[0].lower() in cont: return True
    return False

def extract_pdfplumber(path, cfg):
    import pdfplumber
    all_blocks = []
    with pdfplumber.open(path) as pdf:
        for page in pdf.pages:
            words = page.extract_words(keep_blank_chars=True, x_tolerance=3, y_tolerance=3)
            if not words: continue
            sorted_w = sorted(words, key=lambda w: (round(w["top"]/5), w["x0"]))
            lines, cur_line, cur_y = [], [], None
            for w in sorted_w:
                wy = round(w["top"]/5)
                if cur_y is None or wy == cur_y:
                    cur_line.append(w); cur_y = wy
                else:
                    if cur_line: lines.append(" ".join(x["text"] for x in cur_line))
                    cur_line, cur_y = [w], wy
            if cur_line: lines.append(" ".join(x["text"] for x in cur_line))
            para = []
            for line in lines:
                line = line.strip()
                if not line: continue
                if para and should_join(para[-1], line):
                    if para[-1].endswith("-"): para[-1] = para[-1][:-1] + line
                    else: para[-1] += " " + line
                else: para.append(line)
            all_blocks.extend(para)
    return "\n\n".join(all_blocks)

def extract_pymupdf(path, cfg):
    import fitz
    doc = fitz.open(path)
    text = ""
    for page in doc:
        text += page.get_text() + "\n"
    doc.close()
    return text

def clean_text(text, cfg):
    if cfg.skip_toc:
        for marker in ["table of contents", "sommaire", "table des matieres"]:
            if marker in text.lower():
                idx = text.lower().find(marker)
                rest = text[idx:]
                for i, line in enumerate(rest.split("\n")):
                    if len(line) > 150 and not re.search(r"\.{3,}\s*\d+", line):
                        text = text[:idx] + "\n".join(rest.split("\n")[i:])
                        break
    if cfg.remove_page_numbers:
        text = re.sub(r"\n\s*\d{1,4}\s*\n", "\n", text)
        text = re.sub(r"\n\s*-\s*\d{1,4}\s*-\s*\n", "\n", text)
    text = re.sub(r"-\n(\w)", r"\1", text)
    text = re.sub(r" +", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    for p, r in [(r"\bM\.\s", "Monsieur "), (r"\bMme\b", "Madame"),
                 (r"\bDr\.\s", "Docteur "), (r"\bMr\.\s", "Mister "),
                 (r"\bMrs\.\s", "Missus "), (r"\bMs\.\s", "Miss ")]:
        text = re.sub(p, r, text)
    return text.strip()

def extract(path, cfg=None):
    if cfg is None: cfg = Config()
    try:
        text = extract_pdfplumber(path, cfg)
        if text and len(text) > 100:
            return clean_text(text, cfg), "pdfplumber"
    except: pass
    try:
        text = extract_pymupdf(path, cfg)
        if text and len(text) > 100:
            return clean_text(text, cfg), "pymupdf"
    except: pass
    raise ValueError("Extraction failed")

if __name__ == "__main__":
    import argparse
    p = argparse.ArgumentParser()
    p.add_argument("pdf")
    p.add_argument("--output", "-o")
    p.add_argument("--keep-toc", action="store_true")
    p.add_argument("--debug", action="store_true")
    a = p.parse_args()
    cfg = Config()
    cfg.skip_toc = not a.keep_toc
    cfg.debug = a.debug
    text, method = extract(a.pdf, cfg)
    print(f"Method: {method}", file=sys.stderr)
    print(f"Chars: {len(text)}", file=sys.stderr)
    if a.output:
        with open(a.output, "w", encoding="utf-8") as f: f.write(text)
        print(f"Saved: {a.output}", file=sys.stderr)
    else:
        print(text)
EOFPY
chmod +x "$PROJECT_DIR/lib/pdf_extract.py"
log_ok "pdf_extract.py"

# ============================================================================
# Main script
# ============================================================================
cat > "$PROJECT_DIR/pdf-to-speech.sh" << 'EOFMAIN'
#!/bin/bash
# PDF to Speech - RAM-Aware Processing with Fixed Filename Generation
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Use disk-based temp (not tmpfs)
export TMPDIR="$SCRIPT_DIR/tmp"
mkdir -p "$TMPDIR"

PIPER="./tts/piper/piper"; VOICES="./tts/voices"; OUT="./tts/output"
VOICE="" LANG="" SPEED="1.2" DEBUG=false
CHUNK_SIZE=15000
CHUNK_TIMEOUT=600

# Auto-detect best voice quality based on available memory
detect_voice_quality() {
    local ram_kb=$(grep MemTotal /proc/meminfo | awk '{print $2}')
    local swap_kb=$(grep SwapTotal /proc/meminfo | awk '{print $2}')
    local total_gb=$(( (ram_kb + swap_kb) / 1024 / 1024 ))
    
    # Conservative thresholds
    # low: ~2GB (safe for <16GB total)
    # medium: ~8-10GB (safe for 16-32GB total)
    # high: ~15GB+ (safe for 32GB+ total)
    if [ "$total_gb" -ge 32 ]; then
        echo "high"
    elif [ "$total_gb" -ge 16 ]; then
        echo "medium"
    else
        echo "low"
    fi
}

show_help() {
    echo "PDF to Speech - RAM-Aware Processing"
    echo ""
    echo "Usage: ./pdf-to-speech.sh <pdf> [options]"
    echo ""
    echo "Options:"
    echo "  --lang fr|en       Force language"
    echo "  --voice NAME       Voice name (e.g., fr-siwis, en-amy)"
    echo "  --quality low|medium|high  Force voice quality (auto-detected by default)"
    echo "  --speed 0.5-2.0    Speech speed (default: 1.2, higher=slower)"
    echo "  --chunk-size N     Characters per chunk (default: 15000)"
    echo "  --timeout N        Seconds per chunk timeout (default: 600)"
    echo "  --output FILE      Output MP3 path (auto-generated with metadata)"
    echo "  --keep-toc         Keep table of contents"
    echo "  --debug            Enable debug output"
    echo ""
    echo "Output filename format: basename_lang_voice-quality_sSpeed.mp3"
    echo ""
    echo "Available voices:"
    echo "  French: fr-siwis, fr-gilles"
    echo "  English: en-amy, en-ryan"
    echo ""
    echo "Quality levels:"
    echo "  low    - ~2GB RAM needed, fastest processing"
    echo "  medium - ~8-10GB RAM needed, better quality"
    echo "  high   - ~15GB+ RAM needed, best quality"
    echo ""
    echo "Examples:"
    echo "  ./pdf-to-speech.sh document.pdf"
    echo "  ./pdf-to-speech.sh book.pdf --quality high --speed 1.0"
    echo "  ./pdf-to-speech.sh report.pdf --lang fr --voice fr-gilles"
}

QUALITY=""
while [[ $# -gt 0 ]]; do
    case $1 in
        --lang) LANG="$2"; shift 2 ;;
        --voice) VOICE="$2"; shift 2 ;;
        --quality) QUALITY="$2"; shift 2 ;;
        --speed) SPEED="$2"; shift 2 ;;
        --chunk-size) CHUNK_SIZE="$2"; shift 2 ;;
        --timeout) CHUNK_TIMEOUT="$2"; shift 2 ;;
        --output) OUTPUT="$2"; shift 2 ;;
        --keep-toc) KEEP_TOC="--keep-toc"; shift ;;
        --debug) DEBUG=true; shift ;;
        --help|-h) show_help; exit 0 ;;
        -*) shift ;;
        *) [ -z "$INPUT" ] && INPUT="$1"; shift ;;
    esac
done

[ -z "$INPUT" ] && { show_help; exit 1; }
[ ! -f "$INPUT" ] && { echo "[ERROR] File not found: $INPUT"; exit 1; }

# Auto-detect quality if not specified
[ -z "$QUALITY" ] && QUALITY=$(detect_voice_quality)

echo "=== PDF to Speech ==="
echo "Input: $INPUT"
echo "Quality: $QUALITY | Speed: $SPEED | Chunk: $CHUNK_SIZE"

# Extract text
TXT=$(mktemp -p "$TMPDIR")
python3 ./lib/pdf_extract.py "$INPUT" -o "$TXT" $KEEP_TOC 2>&1 | head -3

CHARS=$(wc -c < "$TXT")
[ "$CHARS" -lt 50 ] && { echo "[ERROR] Extraction failed"; rm -f "$TXT"; exit 1; }
echo "Extracted: $CHARS chars"

# Detect language if not specified
if [ -z "$LANG" ]; then
    LANG=$(python3 -c "
from langdetect import detect
try: print('fr' if detect(open('$TXT').read(3000))=='fr' else 'en')
except: print('en')
" 2>/dev/null || echo "en")
fi

# Select voice if not specified
if [ -z "$VOICE" ]; then
    [ "$LANG" = "fr" ] && VOICE="fr-siwis" || VOICE="en-amy"
fi

# Construct full voice filename with quality
VOICE_FILE="${VOICE}-${QUALITY}"

# Check if voice exists, if not try fallback to lower quality
if [ ! -f "$VOICES/${VOICE_FILE}.onnx" ]; then
    echo "[WARN] Voice not found: $VOICE_FILE"
    
    # Try fallback qualities
    if [ "$QUALITY" = "high" ]; then
        echo "[INFO] Trying fallback to medium quality..."
        VOICE_FILE="${VOICE}-medium"
        QUALITY="medium"
    fi
    
    if [ ! -f "$VOICES/${VOICE_FILE}.onnx" ] && [ "$QUALITY" = "medium" ]; then
        echo "[INFO] Trying fallback to low quality..."
        VOICE_FILE="${VOICE}-low"
        QUALITY="low"
    fi
fi

# Final check
if [ ! -f "$VOICES/${VOICE_FILE}.onnx" ]; then
    echo "[ERROR] Voice not found: $VOICE_FILE (even after fallback attempts)"
    echo "Available voices:"
    ls -1 "$VOICES"/*.onnx 2>/dev/null | xargs -I{} basename {} .onnx | sed 's/^/  /'
    rm -f "$TXT"
    exit 1
fi
echo "Lang: $LANG | Voice: $VOICE_FILE"

# Generate descriptive output filename if not specified
if [ -z "$OUTPUT" ]; then
    BASENAME=$(basename "$INPUT" .pdf)
    # Format: basename_lang_voice-quality_sSpeed.mp3
    OUTPUT="$OUT/${BASENAME}_${LANG}_${VOICE_FILE}_s${SPEED}.mp3"
fi

mkdir -p "$OUT"

# Add pauses between paragraphs
python3 -c "
import re
t = open('$TXT', encoding='utf-8').read()
t = re.sub(r'\n\n+', '\n...\n', t)
open('$TXT', 'w', encoding='utf-8').write(t)
"

# Process
if [ "$CHARS" -le "$CHUNK_SIZE" ]; then
    echo "Processing: single pass"
    WAV=$(mktemp -p "$TMPDIR" --suffix=.wav)
    timeout "$CHUNK_TIMEOUT" "$PIPER" --model "$VOICES/${VOICE_FILE}.onnx" --output_file "$WAV" --length_scale "$SPEED" < "$TXT"
    ffmpeg -y -i "$WAV" -codec:a libmp3lame -qscale:a 2 "$OUTPUT" -loglevel warning
    rm -f "$TXT" "$WAV"
else
    # Large file - chunk processing
    WORK_DIR=$(mktemp -d -p "$TMPDIR")
    trap "rm -rf '$WORK_DIR'" EXIT
    
    echo "Splitting into chunks..."
    python3 << PYEOF
import os
text = open('$TXT', encoding='utf-8').read()
chunk_size = $CHUNK_SIZE
chunks = []
current = ""

for para in text.split('\n'):
    if len(current) + len(para) + 1 > chunk_size and current:
        chunks.append(current.strip())
        current = para + '\n'
    else:
        current += para + '\n'
if current.strip():
    chunks.append(current.strip())

for i, chunk in enumerate(chunks):
    with open(f'$WORK_DIR/chunk_{i:04d}.txt', 'w', encoding='utf-8') as f:
        f.write(chunk)
print(f"Created {len(chunks)} chunks")
PYEOF

    CHUNK_COUNT=$(ls -1 "$WORK_DIR"/chunk_*.txt 2>/dev/null | wc -l)
    echo "Processing: $CHUNK_COUNT chunks"
    
    CHUNK_NUM=0
    FAILED=0
    for CHUNK_TXT in "$WORK_DIR"/chunk_*.txt; do
        CHUNK_NUM=$((CHUNK_NUM + 1))
        CHUNK_WAV="${CHUNK_TXT%.txt}.wav"
        CHUNK_MP3="${CHUNK_TXT%.txt}.mp3"
        printf "\r  Chunk %d/%d ...          " "$CHUNK_NUM" "$CHUNK_COUNT"
        
        if timeout "$CHUNK_TIMEOUT" "$PIPER" --model "$VOICES/${VOICE_FILE}.onnx" --output_file "$CHUNK_WAV" --length_scale "$SPEED" < "$CHUNK_TXT" 2>/dev/null; then
            ffmpeg -y -i "$CHUNK_WAV" -codec:a libmp3lame -qscale:a 2 "$CHUNK_MP3" -loglevel error
            rm -f "$CHUNK_WAV"
        else
            echo ""
            echo "[WARN] Chunk $CHUNK_NUM failed, skipping"
            FAILED=$((FAILED + 1))
        fi
        
        rm -f "$CHUNK_TXT"
        sync
    done
    printf "\r  Completed %d/%d chunks       \n" "$((CHUNK_COUNT - FAILED))" "$CHUNK_COUNT"
    
    # Concatenate
    echo "Concatenating..."
    for f in "$WORK_DIR"/chunk_*.mp3; do
        [ -f "$f" ] && echo "file '$f'"
    done > "$WORK_DIR/files.txt"
    
    if [ -s "$WORK_DIR/files.txt" ]; then
        ffmpeg -y -f concat -safe 0 -i "$WORK_DIR/files.txt" -codec:a copy "$OUTPUT" -loglevel warning
    else
        echo "[ERROR] No audio chunks produced"
        exit 1
    fi
    
    rm -f "$TXT"
fi

# Summary
if [ -f "$OUTPUT" ]; then
    DURATION=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUTPUT" 2>/dev/null | cut -d. -f1)
    MINS=$((DURATION / 60)); SECS=$((DURATION % 60))
    SIZE=$(du -h "$OUTPUT" | cut -f1)
    echo ""
    echo "Output: $OUTPUT"
    echo "Duration: ${MINS}m ${SECS}s | Size: $SIZE"
fi
EOFMAIN
chmod +x "$PROJECT_DIR/pdf-to-speech.sh"
log_ok "pdf-to-speech.sh"

# ============================================================================
# Verification
# ============================================================================
echo ""
echo "=== Verification ==="
"$PIPER_DIR/piper" --help >/dev/null 2>&1 && log_ok "Piper TTS" || log_err "Piper"
python3 -c "import pdfplumber" 2>/dev/null && log_ok "pdfplumber" || log_err "pdfplumber"
python3 -c "import fitz" 2>/dev/null && log_ok "PyMuPDF" || log_warn "PyMuPDF"
python3 -c "import langdetect" 2>/dev/null && log_ok "langdetect" || log_err "langdetect"

echo ""
echo "=== System Summary ==="
echo "RAM: ${RAM_GB}GB | Swap: ${SWAP_GB}GB | Total: ${TOTAL_MEM_GB}GB"
echo "Recommended voice quality: $VOICE_QUALITY"
echo "Temp directory: $TMP_DIR"

echo ""
echo "=== Installed Voices ==="
ls -1 "$VOICES_DIR"/*.onnx 2>/dev/null | xargs -I{} basename {} .onnx | sed 's/^/  /'

echo ""
echo "=== Complete ==="
echo ""
echo "Usage: ./pdf-to-speech.sh <pdf> [options]"
echo ""
echo "Options:"
echo "  --lang fr|en              Force language (auto-detected by default)"
echo "  --voice NAME              Voice name (e.g., fr-siwis, en-amy)"
echo "  --quality low|medium|high Force voice quality (auto: $VOICE_QUALITY)"
echo "                            Note: Auto-falls back if quality unavailable"
echo "  --speed 0.5-2.0           Speech speed (default: 1.2, higher=slower)"
echo "  --chunk-size N            Characters per chunk (default: 15000)"
echo "  --timeout N               Seconds per chunk timeout (default: 600)"
echo "  --output FILE             Output MP3 path (auto-generated if omitted)"
echo "  --keep-toc                Keep table of contents"
echo "  --debug                   Enable debug output"
echo ""
echo "Output filename format: basename_lang_voice-quality_sSpeed.mp3"
echo ""
echo "Quality levels:"
echo "  low    - ~2GB RAM needed, fastest processing (all voices available)"
echo "  medium - ~8-10GB RAM needed, better quality (fr-siwis, en-amy, en-ryan)"
echo "  high   - ~15GB+ RAM needed, best quality (en-ryan only)"
echo ""
echo "Examples:"
echo "  ./pdf-to-speech.sh document.pdf"
echo "  ./pdf-to-speech.sh book.pdf --quality high --speed 1.0"
echo "  ./pdf-to-speech.sh report.pdf --lang fr --voice fr-gilles --keep-toc"