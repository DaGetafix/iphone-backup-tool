# iPhone to Synology Backup - Smart Version with Better Duplicate Detection
Write-Host "=========================================" -ForegroundColor Cyan
Write-Host "iPhone Backup - Smart Duplicate Detection" -ForegroundColor Yellow  
Write-Host "=========================================" -ForegroundColor Cyan

# Load configuration from file
$configFile = Join-Path $PSScriptRoot "backup-config.txt"

# Default values (if config file missing)
$synologyPath = "\\YOUR_NAS\Backup\Photos"
$iphoneNamePattern = "*iPhone*"
$logPath = Join-Path $PSScriptRoot "backup-log.txt"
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
                    "DESTINATION_PATH" { $synologyPath = $value }
                    "IPHONE_NAME" { $iphoneNamePattern = $value }
                    "LOG_PATH" { 
                        if ($value.StartsWith(".\")) {
                            $logPath = Join-Path $PSScriptRoot $value.Substring(2)
                        } else {
                            $logPath = $value
                        }
                    }
                    "CHECK_DUPLICATES" { $checkDuplicates = $value -eq "true" }
                }
            }
        }
    }
}

# Initialize counters
$copiedCount = 0
$skippedCount = 0
$errorCount = 0
$checkedCount = 0

# Start logging
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
Add-Content -Path $logPath -Value "`n========================================="
Add-Content -Path $logPath -Value "Backup started at: $timestamp"
Add-Content -Path $logPath -Value "========================================="

Write-Host "`nDestination: $synologyPath" -ForegroundColor Cyan

# Check existing files in destination
Write-Host "`nChecking existing files in destination..." -ForegroundColor Yellow
$existingFiles = @{}
try {
    Get-ChildItem -Path $synologyPath -File | ForEach-Object {
        # Store without extension for comparison
        $nameWithoutExt = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
        $existingFiles[$nameWithoutExt] = $true
        
        # Also store with full name
        $existingFiles[$_.Name] = $true
    }
    Write-Host "Found $($existingFiles.Count / 2) existing files in backup folder" -ForegroundColor Green
}
catch {
    Write-Host "Could not check existing files: $_" -ForegroundColor Red
}

# Function to copy files
function Copy-iPhoneFiles {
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
                            
                            # Check if this file (without extension) already exists
                            if ($existingFiles.ContainsKey($fileName)) {
                                $folderSkipped++
                                $script:skippedCount++
                                Continue  # Skip this file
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
                            
                            # Check again with new filename
                            if ($existingFiles.ContainsKey($fileName) -or $existingFiles.ContainsKey([System.IO.Path]::GetFileNameWithoutExtension($fileName))) {
                                $folderSkipped++
                                $script:skippedCount++
                                Continue  # Skip this file
                            }
                            
                            # Copy the file
                            try {
                                $destFolder = $shell.NameSpace($DestinationPath)
                                if ($destFolder) {
                                    $destFolder.CopyHere($file, 20)  # 20 = No UI, overwrite
                                    
                                    # Rename if needed
                                    $tempPath = Join-Path $DestinationPath $originalName
                                    if ((Test-Path $tempPath) -and ($originalName -ne $fileName)) {
                                        Start-Sleep -Milliseconds 200
                                        Rename-Item -Path $tempPath -NewName $fileName -Force -ErrorAction SilentlyContinue
                                    }
                                    
                                    $folderCopied++
                                    $script:copiedCount++
                                    
                                    # Add to existing files list
                                    $existingFiles[$fileName] = $true
                                    $existingFiles[[System.IO.Path]::GetFileNameWithoutExtension($fileName)] = $true
                                    
                                    # Show progress every 50 files
                                    if ($script:copiedCount % 50 -eq 0) {
                                        Write-Host "  Progress: $script:copiedCount copied, $script:skippedCount skipped..." -ForegroundColor Cyan
                                    }
                                }
                            }
                            catch {
                                Write-Host "  Error copying $fileName`: $_" -ForegroundColor Red
                                $script:errorCount++
                            }
                        }
                    }
                    
                    Write-Host "  Folder complete: $folderCopied new, $folderSkipped already backed up" -ForegroundColor DarkGreen
                }
            }
            else {
                # Check other folders too
                Copy-iPhoneFiles -Folder $item.GetFolder -DestinationPath $DestinationPath
            }
        }
    }
}

# Main execution
try {
    # Check destination
    if (!(Test-Path $synologyPath)) {
        Write-Host "Creating destination folder..." -ForegroundColor Yellow
        New-Item -ItemType Directory -Path $synologyPath -Force | Out-Null
    }
    
    # Get iPhone storage
    $shell = New-Object -ComObject Shell.Application
    $iPhoneFound = $false
    
    Write-Host "`nSearching for iPhone..." -ForegroundColor Yellow
    
    foreach ($item in $shell.NameSpace(0x11).Items()) {
        if ($item.Name -like "*iPhone*" -or $item.Name -like "*Apple*") {
            Write-Host "Found: $($item.Name)" -ForegroundColor Green
            
            foreach ($storage in $item.GetFolder.Items()) {
                if ($storage.Name -eq "Internal Storage") {
                    Write-Host "Connected to Internal Storage" -ForegroundColor Green
                    $iPhoneStorage = $storage.GetFolder
                    $iPhoneFound = $true
                    
                    Write-Host "`nNote: iPhone can lock during backup - this is OK!" -ForegroundColor Yellow
                    Write-Host "The backup will continue as long as USB stays connected.`n" -ForegroundColor Yellow
                    
                    # Start copying
                    Copy-iPhoneFiles -Folder $iPhoneStorage -DestinationPath $synologyPath
                    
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
        Write-Host "Files already backed up: $skippedCount" -ForegroundColor Yellow
        Write-Host "Errors: $errorCount" -ForegroundColor Red
        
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
        Write-Host "`nERROR: Could not connect to iPhone" -ForegroundColor Red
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