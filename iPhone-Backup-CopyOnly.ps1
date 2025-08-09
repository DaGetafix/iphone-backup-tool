# iPhone to Synology Backup - Configurable Version
# Reads settings from backup-config.txt

Write-Host "=========================================" -ForegroundColor Cyan
Write-Host "iPhone Backup - Configurable Version" -ForegroundColor Green  
Write-Host "=========================================" -ForegroundColor Cyan

# Load configuration from file
$configFile = "C:\Users\rajes\project\iphoneBU\backup-config.txt"

# Default values (if config file missing)
$synologyPath = "\\CDS17\Backup Folder\photo\Rajesh\Rajesh iPhone Photo BU"
$iphoneNamePattern = "*iPhone*"
$logPath = "C:\Users\rajes\project\iphoneBU\backup-log-safe.txt"
$checkDuplicates = $true

# Read configuration file
if (Test-Path $configFile) {
    Write-Host "Loading configuration from: $configFile" -ForegroundColor Yellow
    
    Get-Content $configFile | ForEach-Object {
        $line = $_.Trim()
        if ($line -and !$line.StartsWith("#")) {
            $parts = $line -split "=", 2
            if ($parts.Count -eq 2) {
                $key = $parts[0].Trim()
                $value = $parts[1].Trim()
                
                switch ($key) {
                    "DESTINATION_PATH" { 
                        $synologyPath = $value
                        Write-Host "  Destination: $value" -ForegroundColor Gray
                    }
                    "IPHONE_NAME" { 
                        $iphoneNamePattern = $value
                        Write-Host "  iPhone Pattern: $value" -ForegroundColor Gray
                    }
                    "LOG_PATH" { 
                        $logPath = $value
                        Write-Host "  Log Path: $value" -ForegroundColor Gray
                    }
                    "CHECK_DUPLICATES" {
                        $checkDuplicates = $value -eq "true"
                        Write-Host "  Check Duplicates: $value" -ForegroundColor Gray
                    }
                }
            }
        }
    }
    Write-Host "Configuration loaded successfully!`n" -ForegroundColor Green
}
else {
    Write-Host "No config file found. Using default settings." -ForegroundColor Yellow
    Write-Host "Create backup-config.txt to customize paths.`n" -ForegroundColor Yellow
}

# Initialize counters
$copiedCount = 0
$skippedCount = 0
$errorCount = 0
$checkedCount = 0

# Start logging
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
Add-Content -Path $logPath -Value "`n========================================="
Add-Content -Path $logPath -Value "Configurable Backup started at: $timestamp"
Add-Content -Path $logPath -Value "Destination: $synologyPath"
Add-Content -Path $logPath -Value "========================================="

Write-Host "Backup Settings:" -ForegroundColor Cyan
Write-Host "  Destination: $synologyPath" -ForegroundColor White
Write-Host "  iPhone Pattern: $iphoneNamePattern" -ForegroundColor White
Write-Host "  Check Duplicates: $checkDuplicates" -ForegroundColor White
Write-Host ""

# Check existing files in destination (if duplicate checking enabled)
$existingFiles = @{}
if ($checkDuplicates) {
    Write-Host "Checking existing files in destination..." -ForegroundColor Yellow
    try {
        if (Test-Path $synologyPath) {
            Get-ChildItem -Path $synologyPath -File | ForEach-Object {
                # Store without extension for comparison
                $nameWithoutExt = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
                $existingFiles[$nameWithoutExt] = $true
                
                # Also store with full name
                $existingFiles[$_.Name] = $true
            }
            Write-Host "Found $($existingFiles.Count / 2) existing files in backup folder" -ForegroundColor Green
        }
        else {
            Write-Host "Destination folder doesn't exist. Will be created." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "Could not check existing files: $_" -ForegroundColor Red
    }
}
else {
    Write-Host "Duplicate checking disabled - will copy all files" -ForegroundColor Yellow
}

# Function to copy files SAFELY
function Copy-iPhoneFilesSafely {
    param (
        [Parameter(Mandatory=$true)]$Folder,
        [Parameter(Mandatory=$true)][string]$DestinationPath
    )
    
    foreach ($item in $Folder.Items()) {
        if ($item.IsFolder) {
            $folderName = $item.Name
            
            # Process date folders
            if ($folderName -match '^\d{6}__$') {
                $folderItems = $item.GetFolder.Items()
                $fileCount = 0
                
                foreach ($file in $folderItems) {
                    if (!$file.IsFolder) {
                        $fileCount++
                    }
                }
                
                if ($fileCount -gt 0) {
                    Write-Host "`nProcessing folder: $folderName ($fileCount files)" -ForegroundColor Gray
                    $folderCopied = 0
                    $folderSkipped = 0
                    
                    foreach ($file in $folderItems) {
                        if (!$file.IsFolder) {
                            $script:checkedCount++
                            $fileName = $file.Name
                            $originalName = $fileName
                            
                            # Check duplicates if enabled
                            if ($checkDuplicates) {
                                if ($existingFiles.ContainsKey($fileName)) {
                                    $folderSkipped++
                                    $script:skippedCount++
                                    Continue  # Skip this file
                                }
                            }
                            
                            # Add extension if missing
                            if ($fileName -notmatch '\.\w+$') {
                                if ($fileName -match '^IMG_|^DSC|^PHOTO') {
                                    $fileName = "$fileName.jpg"
                                }
                                elseif ($fileName -match '^VID_|^MOV_') {
                                    $fileName = "$fileName.mov"
                                }
                                else {
                                    $fileName = "$fileName.jpg"
                                }
                            }
                            
                            # Check again with new filename if duplicate checking enabled
                            if ($checkDuplicates) {
                                if ($existingFiles.ContainsKey($fileName) -or $existingFiles.ContainsKey([System.IO.Path]::GetFileNameWithoutExtension($fileName))) {
                                    $folderSkipped++
                                    $script:skippedCount++
                                    Continue  # Skip this file
                                }
                            }
                            
                            # SAFE COPY - Using parameter 16 ONLY (no move/delete)
                            try {
                                $destFolder = $shell.NameSpace($DestinationPath)
                                if ($destFolder) {
                                    # Use 16 = Respond "Yes to All" WITHOUT move/delete flags
                                    $destFolder.CopyHere($file, 16)
                                    
                                    # Wait a bit for copy to start
                                    Start-Sleep -Milliseconds 300
                                    
                                    # Rename if needed
                                    $tempPath = Join-Path $DestinationPath $originalName
                                    if ((Test-Path $tempPath) -and ($originalName -ne $fileName)) {
                                        Start-Sleep -Milliseconds 200
                                        Rename-Item -Path $tempPath -NewName $fileName -Force -ErrorAction SilentlyContinue
                                    }
                                    
                                    $folderCopied++
                                    $script:copiedCount++
                                    
                                    # Add to existing files list
                                    if ($checkDuplicates) {
                                        $existingFiles[$fileName] = $true
                                        $existingFiles[[System.IO.Path]::GetFileNameWithoutExtension($fileName)] = $true
                                    }
                                    
                                    # Show progress every 50 files
                                    if ($script:copiedCount % 50 -eq 0) {
                                        Write-Host "  Progress: $script:copiedCount copied, $script:skippedCount skipped..." -ForegroundColor Cyan
                                    }
                                    
                                    # Small delay to prevent overwhelming
                                    if ($script:copiedCount % 10 -eq 0) {
                                        Start-Sleep -Milliseconds 100
                                    }
                                }
                            }
                            catch {
                                Write-Host "  Error copying $fileName`: $_" -ForegroundColor Red
                                $script:errorCount++
                                Add-Content -Path $logPath -Value "ERROR copying $fileName`: $_"
                            }
                        }
                    }
                    
                    if ($checkDuplicates) {
                        Write-Host "  Folder complete: $folderCopied new, $folderSkipped already backed up" -ForegroundColor DarkGreen
                    }
                    else {
                        Write-Host "  Folder complete: $folderCopied files copied" -ForegroundColor DarkGreen
                    }
                    Add-Content -Path $logPath -Value "$folderName`: $folderCopied copied, $folderSkipped skipped"
                }
            }
            else {
                # Check other folders too (like DCIM if present)
                Copy-iPhoneFilesSafely -Folder $item.GetFolder -DestinationPath $DestinationPath
            }
        }
    }
}

# Main execution
try {
    # Check/create destination
    if (!(Test-Path $synologyPath)) {
        Write-Host "Creating destination folder: $synologyPath" -ForegroundColor Yellow
        New-Item -ItemType Directory -Path $synologyPath -Force | Out-Null
    }
    
    # Get iPhone storage
    $shell = New-Object -ComObject Shell.Application
    $iPhoneFound = $false
    
    Write-Host "`nSearching for device matching: $iphoneNamePattern" -ForegroundColor Yellow
    
    foreach ($item in $shell.NameSpace(0x11).Items()) {
        if ($item.Name -like $iphoneNamePattern) {
            Write-Host "Found: $($item.Name)" -ForegroundColor Green
            
            foreach ($storage in $item.GetFolder.Items()) {
                if ($storage.Name -eq "Internal Storage") {
                    Write-Host "Connected to Internal Storage" -ForegroundColor Green
                    $iPhoneStorage = $storage.GetFolder
                    $iPhoneFound = $true
                    
                    Write-Host "`n[SAFE COPY MODE]" -ForegroundColor Green
                    Write-Host "- Files will be COPIED only (not moved/deleted)" -ForegroundColor Green
                    Write-Host "- iPhone can lock during backup - this is OK!" -ForegroundColor Yellow
                    Write-Host "- After backup, manually delete from iPhone if desired`n" -ForegroundColor Yellow
                    
                    # Start copying
                    Copy-iPhoneFilesSafely -Folder $iPhoneStorage -DestinationPath $synologyPath
                    
                    break
                }
            }
            if ($iPhoneFound) { break }
        }
    }
    
    if ($iPhoneFound) {
        # Summary
        Write-Host "`n=========================================" -ForegroundColor Cyan
        Write-Host "BACKUP COMPLETE!" -ForegroundColor Green
        Write-Host "=========================================" -ForegroundColor Cyan
        Write-Host "Files checked: $checkedCount" -ForegroundColor White
        Write-Host "New files copied: $copiedCount" -ForegroundColor Green
        if ($checkDuplicates) {
            Write-Host "Files already backed up: $skippedCount" -ForegroundColor Yellow
        }
        Write-Host "Errors: $errorCount" -ForegroundColor Red
        Write-Host "`n[REMINDER] Files are still on your iPhone!" -ForegroundColor Green
        Write-Host "Delete manually from iPhone Photos app if needed." -ForegroundColor Yellow
        
        # Log summary
        Add-Content -Path $logPath -Value "`n--- Summary ---"
        Add-Content -Path $logPath -Value "Files checked: $checkedCount"
        Add-Content -Path $logPath -Value "New files copied: $copiedCount"
        Add-Content -Path $logPath -Value "Already backed up: $skippedCount"
        Add-Content -Path $logPath -Value "Errors: $errorCount"
        Add-Content -Path $logPath -Value "Completed at: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        
        if ($copiedCount -eq 0 -and $skippedCount -gt 0) {
            Write-Host "`nAll files are already backed up!" -ForegroundColor Green
        }
    }
    else {
        Write-Host "`nERROR: Could not find device matching: $iphoneNamePattern" -ForegroundColor Red
        Write-Host "Check that iPhone is connected and unlocked" -ForegroundColor Yellow
        Write-Host "Edit backup-config.txt if device name is different" -ForegroundColor Yellow
    }
}
catch {
    Write-Host "`nFatal error: $_" -ForegroundColor Red
    Add-Content -Path $logPath -Value "FATAL ERROR: $_"
}
finally {
    if ($shell) {
        [System.Runtime.Interopservices.Marshal]::ReleaseComObject($shell) | Out-Null
    }
    
    Write-Host "`nPress any key to exit..."
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
}