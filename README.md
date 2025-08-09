# iPhone Backup Tool

A PowerShell-based tool to backup photos and videos from iPhone to NAS or local storage via Windows.

## Features

- 📱 Direct iPhone to NAS/folder backup via USB
- 🔄 Smart duplicate detection - only copies new files
- 📁 Preserves all photos/videos with proper extensions
- ⚙️ Configurable paths via simple text file
- 🔒 Two modes: Copy-Only (safe) or Move (copy + delete)

## Requirements

- Windows 10/11
- iTunes or Apple Mobile Device Support installed
- iPhone connected via USB
- PowerShell (built into Windows)

## Quick Start

1. **Edit `backup-config.txt`** with your settings:
   ```
   DESTINATION_PATH=\\YOUR_NAS\Photos
   IPHONE_NAME=*iPhone*
   LOG_PATH=.\backup-log.txt
   CHECK_DUPLICATES=true
   ```

2. **Choose your backup mode:**
   - `Run-CopyOnly.bat` - Copies files, leaves originals on iPhone (SAFE)
   - `Run-MoveDelete.bat` - Moves files (copies then deletes from iPhone)

3. **Connect iPhone** via USB and unlock it
4. **Trust This Computer** when prompted on iPhone
5. **Run the batch file** of your choice

## Configuration

Edit `backup-config.txt` to customize:

| Setting | Description | Example |
|---------|-------------|---------|
| DESTINATION_PATH | Where to backup files | `\\NAS\Backup` or `D:\Photos` |
| IPHONE_NAME | iPhone identifier pattern | `*iPhone*` or `Apple iPhone` |
| LOG_PATH | Log file location | `.\backup-log.txt` |
| CHECK_DUPLICATES | Skip existing files | `true` or `false` |

## How It Works

1. Connects to iPhone via Windows Shell interface
2. Scans all photo folders (date-based like 202312__)
3. Checks for existing files in destination (if enabled)
4. Copies new files with proper extensions (.jpg, .mov)
5. Logs all operations

## File Structure

```
iphone-backup-tool/
├── backup-config.txt           # Configuration file
├── iPhone-Backup-CopyOnly.ps1  # Safe copy script
├── iPhone-Backup-Move-Delete.ps1 # Move (copy+delete) script
├── Run-CopyOnly.bat            # Run safe backup
├── Run-MoveDelete.bat          # Run move backup
└── README.md                   # This file
```

## Modes Explained

### Copy-Only Mode (Recommended)
- Copies files to destination
- Leaves originals on iPhone
- Manual deletion required
- Use when: First time backing up, testing

### Move-Delete Mode
- Copies files to destination
- Deletes from iPhone after successful copy
- Automatic cleanup
- Use when: Regular backups, need to free iPhone space

## Troubleshooting

### iPhone not detected
- Ensure iTunes/Apple Mobile Device Support is installed
- Unlock iPhone and tap "Trust This Computer"
- Reconnect USB cable

### No photos found
- Check if photos are stored locally (not just in iCloud)
- Open Photos app on iPhone once
- Settings > Photos > Download and Keep Originals

### Access denied to NAS
- Check network path is accessible
- Verify permissions on destination folder
- Try mapping network drive first

## Notes

- iPhone can lock during backup - this is OK, backup continues
- First backup copies all files, subsequent runs only new files
- Files appear without extensions on iPhone but are saved with .jpg/.mov
- Backup continues even if iPhone screen locks

## Safety

The Copy-Only mode is completely safe and read-only. The Move-Delete mode will remove files from iPhone after copying - use with caution.

## License

MIT License - Free to use and modify

## Author

Created for easy iPhone to NAS backup on Windows