# Changelog

## Current Release

### Features

#### Core Functionality
- **PDF to MP3 Conversion**: Convert any PDF document to spoken audio
- **100% Offline**: No cloud services required, complete privacy
- **Multi-Language Support**: French and English voices included
- **Large Document Support**: Chunk-based processing for documents of any size

#### Voice Quality System
- **RAM-Aware Selection**: Automatically detects available memory and selects appropriate quality
- **Three Quality Levels**: Low (~2GB), Medium (~8-10GB), High (~15GB+)
- **Automatic Fallback**: Gracefully degrades if requested quality unavailable
- **Multiple Voices**: French (siwis, gilles) and English (amy, ryan) options

#### Text Processing
- **Smart Extraction**: Uses pdfplumber and PyMuPDF for robust text extraction
- **OCR Fallback**: Tesseract OCR for scanned documents (French + English)
- **Intelligent Cleanup**: Removes page numbers, headers, footers
- **Hyphenation Handling**: Properly joins hyphenated words across lines
- **Multi-Column Support**: Handles complex PDF layouts

#### Audio Generation
- **Piper TTS**: Fast, local neural text-to-speech engine
- **Speed Control**: Adjustable speech rate (0.5-2.0)
- **MP3 Output**: High-quality LAME encoding via FFmpeg
- **Paragraph Pauses**: Natural breaks between paragraphs

#### System Optimization
- **Swap Management**: Automatic swap configuration for low-RAM systems
- **Disk-Based Temp**: Avoids tmpfs to prevent memory issues
- **Architecture Support**: x86_64, ARM64, ARMv7
- **Chunk Processing**: Configurable chunk size and timeouts

### Available Voices

| Voice | Language | Quality Levels |
|-------|----------|----------------|
| fr-siwis | French | low, medium |
| fr-gilles | French | low |
| en-amy | English | low, medium |
| en-ryan | English | low, medium, high |

### Output Format

Automatic filename generation:
```
{basename}_{lang}_{voice}-{quality}_s{speed}.mp3
```

Example: `report_fr_fr-siwis-medium_s1.2.mp3`

---

## Development History

The project evolved through multiple iterations focused on:

1. **Reliability**: Robust PDF text extraction with multiple fallback methods
2. **Memory Efficiency**: RAM-aware voice selection preventing OOM crashes
3. **Quality Options**: Multiple voice quality levels for different hardware
4. **User Experience**: Automatic language detection and sensible defaults
5. **Large Documents**: Chunk-based processing with progress feedback

### Key Improvements Over Development

- Added automatic swap configuration
- Implemented disk-based temp directory (not tmpfs)
- Added quality fallback mechanism
- Improved filename generation with descriptive names
- Added OCR support for scanned PDFs
- Implemented chunk timeout handling
- Added progress indicators for long conversions

---

## Technical Details

### Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| Piper TTS | 2023.11.14-2 | Neural text-to-speech |
| FFmpeg | 4.x+ | Audio encoding |
| pdfplumber | Latest | PDF text extraction |
| PyMuPDF | Latest | Alternative PDF extraction |
| langdetect | Latest | Language detection |
| Tesseract | 4.x+ | OCR for scanned PDFs |

### Resource Requirements

| Quality | Peak RAM | Processing Speed |
|---------|----------|------------------|
| Low | ~2GB | ~10x realtime |
| Medium | ~8-10GB | ~5x realtime |
| High | ~15GB+ | ~2x realtime |

### Supported Architectures

- x86_64 (Intel/AMD 64-bit)
- aarch64/arm64 (ARM 64-bit, including Apple Silicon via Linux VM)
- armv7l (ARM 32-bit, Raspberry Pi 3 and earlier)

---

## Known Limitations

1. **No Windows Support**: Linux only (Piper TTS limitation)
2. **Memory Intensive**: High-quality voices require significant RAM
3. **No Streaming**: Full file must be processed before playback
4. **English/French Only**: Current voice models limited to these languages
5. **No GUI**: Command-line interface only

---

## Future Considerations

Potential improvements:
- Additional language voices (German, Spanish, Italian)
- Web interface for easier use
- Real-time streaming output
- Batch processing multiple PDFs
- Voice customization options
