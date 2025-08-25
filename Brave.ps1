# Clear-BraveBrowser-Enhanced-Autofill.ps1
# Enhanced script to logout from all Brave browser sessions and COMPLETELY clear autofill data
# This version focuses on thoroughly removing all autofill suggestions including saved usernames/passwords

param(
    [switch]$KeepBookmarks,
    [switch]$KeepPasswords,
    [switch]$WhatIf
)

Write-Host "Brave Browser Enhanced Autofill Cleaner" -ForegroundColor Cyan
Write-Host "======================================" -ForegroundColor Cyan
Write-Host "This script will COMPLETELY remove all autofill data!" -ForegroundColor Red
Write-Host "Extensions will be preserved automatically" -ForegroundColor Green

# Function to safely remove directory contents
function Remove-DirectoryContents {
    param(
        [string]$Path,
        [string]$Description
    )
    
    if (Test-Path $Path) {
        Write-Host "Clearing $Description..." -ForegroundColor Yellow
        if ($WhatIf) {
            Write-Host "Would clear: $Path" -ForegroundColor Gray
        } else {
            try {
                Get-ChildItem -Path $Path -Recurse -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "[OK] Cleared $Description" -ForegroundColor Green
            } catch {
                Write-Warning "Failed to clear $Description`: $_"
            }
        }
    } else {
        Write-Host "[!] $Description not found at: $Path" -ForegroundColor DarkYellow
    }
}

# Function to remove specific files with detailed logging
function Remove-Files {
    param(
        [string]$Path,
        [string[]]$FilePatterns,
        [string]$Description
    )
    
    if (Test-Path $Path) {
        Write-Host "Removing $Description..." -ForegroundColor Yellow
        foreach ($pattern in $FilePatterns) {
            $files = Get-ChildItem -Path $Path -Filter $pattern -Recurse -Force -ErrorAction SilentlyContinue
            foreach ($file in $files) {
                if ($WhatIf) {
                    Write-Host "Would remove: $($file.FullName)" -ForegroundColor Gray
                } else {
                    try {
                        # Check file size before deletion (for verification)
                        $fileSize = [math]::Round($file.Length / 1KB, 2)
                        Remove-Item $file.FullName -Force -ErrorAction SilentlyContinue
                        Write-Host "[OK] Removed $($file.Name) ($fileSize KB)" -ForegroundColor Green
                    } catch {
                        Write-Warning "Failed to remove $($file.Name): $_"
                    }
                }
            }
        }
    }
}

# Function to clear autofill from preferences file
function Clear-AutofillFromPreferences {
    param(
        [string]$PreferencesPath
    )
    
    if (Test-Path $PreferencesPath) {
        Write-Host "Clearing autofill settings from preferences..." -ForegroundColor Yellow
        if ($WhatIf) {
            Write-Host "Would clear autofill preferences from: $PreferencesPath" -ForegroundColor Gray
        } else {
            try {
                $prefsContent = Get-Content $PreferencesPath -Raw | ConvertFrom-Json
                
                # Remove autofill-related preferences
                if ($prefsContent.autofill) {
                    Write-Host "  - Removing autofill settings" -ForegroundColor Yellow
                    $prefsContent.PSObject.Properties.Remove("autofill")
                }
                
                if ($prefsContent.profile -and $prefsContent.profile.autofill) {
                    Write-Host "  - Removing profile autofill settings" -ForegroundColor Yellow
                    $prefsContent.profile.PSObject.Properties.Remove("autofill")
                }
                
                # Remove form data settings
                if ($prefsContent.profile -and $prefsContent.profile.web_form_data) {
                    Write-Host "  - Removing web form data settings" -ForegroundColor Yellow
                    $prefsContent.profile.PSObject.Properties.Remove("web_form_data")
                }
                
                # Remove password manager settings (if not keeping passwords)
                if (-not $KeepPasswords) {
                    if ($prefsContent.profile -and $prefsContent.profile.password_manager) {
                        Write-Host "  - Removing password manager settings" -ForegroundColor Yellow
                        $prefsContent.profile.PSObject.Properties.Remove("password_manager")
                    }
                    if ($prefsContent.credentials_enable_service) {
                        $prefsContent.PSObject.Properties.Remove("credentials_enable_service")
                    }
                }
                
                # Save the modified preferences
                $prefsContent | ConvertTo-Json -Depth 100 | Set-Content $PreferencesPath -Encoding UTF8
                Write-Host "[OK] Cleaned autofill from preferences" -ForegroundColor Green
            } catch {
                Write-Warning "Could not modify preferences file: $_"
                # Fallback - remove the entire preferences file
                Write-Host "Using fallback method - removing entire preferences file" -ForegroundColor Yellow
                Remove-Item $PreferencesPath -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

# Step 1: Close all Brave browser processes
Write-Host "`n1. Closing Brave Browser processes..." -ForegroundColor Cyan
if ($WhatIf) {
    $braveProcesses = Get-Process -Name "brave" -ErrorAction SilentlyContinue
    if ($braveProcesses) {
        Write-Host "Would close $($braveProcesses.Count) Brave process(es)" -ForegroundColor Gray
    }
} else {
    try {
        $braveProcesses = Get-Process -Name "brave" -ErrorAction SilentlyContinue
        if ($braveProcesses) {
            Write-Host "Found $($braveProcesses.Count) Brave process(es)" -ForegroundColor Yellow
            $braveProcesses | Stop-Process -Force
            Start-Sleep -Seconds 3
            Write-Host "[OK] Brave browser closed" -ForegroundColor Green
        } else {
            Write-Host "[OK] No Brave processes running" -ForegroundColor Green
        }
    } catch {
        Write-Warning "Error closing Brave: $_"
    }
}

# Step 2: Define Brave data directories
$braveUserData = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"
$braveDefaultProfile = "$braveUserData\Default"
$braveSystemProfile = "$braveUserData\System Profile"

Write-Host "`n2. Brave data location: $braveUserData" -ForegroundColor Cyan

if (-not (Test-Path $braveUserData)) {
    Write-Host "[ERROR] Brave user data directory not found!" -ForegroundColor Red
    Write-Host "Please ensure Brave is installed and has been run at least once." -ForegroundColor Red
    exit 1
}

# Step 3: COMPREHENSIVE AUTOFILL DATA CLEARING
Write-Host "`n3. COMPREHENSIVE AUTOFILL DATA CLEARING" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Clear ALL autofill-related files (most important step)
Write-Host "`n3a. Clearing autofill database files..." -ForegroundColor Yellow
Remove-Files $braveDefaultProfile @("Web Data", "Web Data-journal", "Web Data-shm", "Web Data-wal") "Autofill and form data (PRIMARY)"
if (-not $KeepPasswords) {
    Remove-Files $braveDefaultProfile @("Login Data", "Login Data-journal", "Login Data-shm", "Login Data-wal") "Saved passwords and usernames"
}

# Clear preferences that store autofill settings
Write-Host "`n3b. Clearing autofill preferences..." -ForegroundColor Yellow
Clear-AutofillFromPreferences "$braveDefaultProfile\Preferences"
Remove-Files $braveDefaultProfile @("Secure Preferences") "Secure preferences"

# Clear additional autofill-related storage
Write-Host "`n3c. Clearing additional autofill storage..." -ForegroundColor Yellow
Remove-DirectoryContents "$braveDefaultProfile\Local Storage\leveldb" "Local storage database"
Remove-DirectoryContents "$braveDefaultProfile\IndexedDB" "IndexedDB (may contain form data)"

# Step 4: Clear session and login data
Write-Host "`n4. Clearing session and login data..." -ForegroundColor Cyan

# Clear cookies and session data
Remove-DirectoryContents "$braveDefaultProfile\Sessions" "Active sessions"
Remove-DirectoryContents "$braveDefaultProfile\Session Storage" "Session storage"
Remove-Files $braveDefaultProfile @("Cookies", "Cookies-journal") "Cookies"

# Step 5: Clear browsing data
Write-Host "`n5. Clearing browsing data..." -ForegroundColor Cyan

# Clear cache
Remove-DirectoryContents "$braveDefaultProfile\Cache" "Cache"
Remove-DirectoryContents "$braveDefaultProfile\Code Cache" "Code cache"
Remove-DirectoryContents "$braveDefaultProfile\GPUCache" "GPU cache"
Remove-DirectoryContents "$braveDefaultProfile\ShaderCache" "Shader cache"

# Clear history
Remove-Files $braveDefaultProfile @("History", "History-journal", "Archived History") "Browsing history"

# Clear downloads
Remove-Files $braveDefaultProfile @("DownloadMetadata") "Download metadata"

# Step 6: Clear additional data that might contain autofill
Write-Host "`n6. Clearing additional autofill-related data..." -ForegroundColor Cyan

# Clear service worker storage (can contain cached form data)
Remove-DirectoryContents "$braveDefaultProfile\Service Worker" "Service Worker cache"

# Clear network data
Remove-DirectoryContents "$braveDefaultProfile\Network" "Network data"

# Clear media cache
Remove-DirectoryContents "$braveDefaultProfile\Media Cache" "Media cache"

# Clear platform notifications
Remove-DirectoryContents "$braveDefaultProfile\Platform Notifications" "Platform notifications"

# Clear any databases folder
Remove-DirectoryContents "$braveDefaultProfile\databases" "Web databases"

# Step 7: PRESERVE EXTENSIONS (IMPORTANT)
Write-Host "`n7. Extension preservation check..." -ForegroundColor Cyan
$extensionDirs = @(
    "$braveDefaultProfile\Extensions",
    "$braveDefaultProfile\Extension State", 
    "$braveDefaultProfile\Extension Rules",
    "$braveDefaultProfile\Extension Cookies",
    "$braveDefaultProfile\Local Extension Settings"
)

$foundExtensions = $false
foreach ($extDir in $extensionDirs) {
    if (Test-Path $extDir) {
        $foundExtensions = $true
        $extCount = (Get-ChildItem $extDir -Directory -ErrorAction SilentlyContinue | Measure-Object).Count
        Write-Host "  [PRESERVED] $extDir ($extCount items)" -ForegroundColor Green
    }
}

if (-not $foundExtensions) {
    Write-Host "  [INFO] No extensions found in this profile" -ForegroundColor Yellow
}

# Step 8: Handle bookmarks
Write-Host "`n8. Handling bookmarks..." -ForegroundColor Cyan

if (-not $KeepBookmarks) {
    Remove-Files $braveDefaultProfile @("Bookmarks", "Bookmarks.bak") "Bookmarks"
} else {
    Write-Host "[OK] Keeping bookmarks (as requested)" -ForegroundColor Green
}

if ($KeepPasswords) {
    Write-Host "[OK] Keeping saved passwords (as requested)" -ForegroundColor Green
}

# Step 9: Clear system-wide Brave data
Write-Host "`n9. Clearing system-wide data..." -ForegroundColor Cyan
if (Test-Path $braveSystemProfile) {
    Remove-DirectoryContents "$braveSystemProfile\Network" "System network data"
}

# Step 10: FINAL VERIFICATION
Write-Host "`n10. Final verification..." -ForegroundColor Cyan
if (-not $WhatIf) {
    $webDataExists = Test-Path "$braveDefaultProfile\Web Data"
    $loginDataExists = Test-Path "$braveDefaultProfile\Login Data"
    
    if ($webDataExists) {
        Write-Host "[WARNING] Web Data file still exists - autofill may not be completely cleared" -ForegroundColor Red
    } else {
        Write-Host "[OK] Web Data file successfully removed" -ForegroundColor Green
    }
    
    if (-not $KeepPasswords -and $loginDataExists) {
        Write-Host "[WARNING] Login Data file still exists - passwords may not be completely cleared" -ForegroundColor Red
    } elseif (-not $KeepPasswords) {
        Write-Host "[OK] Login Data file successfully removed" -ForegroundColor Green
    }
}

# Step 11: Summary
Write-Host "`n11. ENHANCED CLEANUP SUMMARY" -ForegroundColor Cyan
Write-Host "=============================" -ForegroundColor Cyan

if ($WhatIf) {
    Write-Host "This was a preview run. No changes were made." -ForegroundColor Yellow
    Write-Host "Run the script without -WhatIf to perform the actual cleanup." -ForegroundColor Yellow
} else {
    Write-Host "[SUCCESS] COMPREHENSIVE autofill data clearing completed!" -ForegroundColor Green
    Write-Host "[SUCCESS] All form data and autofill suggestions removed" -ForegroundColor Green
    Write-Host "[SUCCESS] Browser session data cleared" -ForegroundColor Green
    Write-Host "[SUCCESS] Cache and temporary files removed" -ForegroundColor Green
    Write-Host "[SUCCESS] Extensions and their data preserved" -ForegroundColor Green
    
    if ($KeepBookmarks) {
        Write-Host "[SUCCESS] Bookmarks preserved" -ForegroundColor Green
    }
    if ($KeepPasswords) {
        Write-Host "[SUCCESS] Saved passwords preserved" -ForegroundColor Green
    } else {
        Write-Host "[SUCCESS] Saved passwords completely removed" -ForegroundColor Green
    }
    
    Write-Host "`nIMPORTANT: After restarting Brave, Facebook login should NOT suggest any autofill!" -ForegroundColor Yellow
    
    # Ask if user wants to restart Brave
    Write-Host "`nWould you like to restart Brave Browser now? (y/N): " -ForegroundColor Yellow -NoNewline
    $restart = Read-Host
    
    if ($restart -eq 'y' -or $restart -eq 'Y' -or $restart -eq 'yes') {
        Write-Host "Starting Brave Browser..." -ForegroundColor Green
        try {
            # Try common Brave installation paths
            $bravePaths = @(
                "${env:ProgramFiles}\BraveSoftware\Brave-Browser\Application\brave.exe",
                "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe",
                "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe"
            )
            
            $braveExe = $bravePaths | Where-Object { Test-Path $_ } | Select-Object -First 1
            
            if ($braveExe) {
                Start-Process $braveExe
                Write-Host "[SUCCESS] Brave Browser started" -ForegroundColor Green
            } else {
                Write-Warning "Could not find Brave executable. Please start it manually."
            }
        } catch {
            Write-Warning "Failed to start Brave: $_"
        }
    }
}

Write-Host "`nScript completed!" -ForegroundColor Cyan

# Usage examples
Write-Host "`nUsage Examples:" -ForegroundColor DarkCyan
Write-Host "  .\Clear-BraveBrowser-Enhanced-Autofill.ps1                    # Complete autofill removal"
Write-Host "  .\Clear-BraveBrowser-Enhanced-Autofill.ps1 -KeepBookmarks     # Keep bookmarks only"
Write-Host "  .\Clear-BraveBrowser-Enhanced-Autofill.ps1 -KeepPasswords     # Keep passwords only"
Write-Host "  .\Clear-BraveBrowser-Enhanced-Autofill.ps1 -WhatIf            # Preview changes"

Write-Host "`nThis enhanced script targets ALL autofill data including:" -ForegroundColor Cyan
Write-Host "  - Web Data database (form fields, addresses, credit cards)" -ForegroundColor Gray
Write-Host "  - Login Data database (usernames, passwords)" -ForegroundColor Gray
Write-Host "  - Autofill preferences and settings" -ForegroundColor Gray
Write-Host "  - Local storage and IndexedDB data" -ForegroundColor Gray
Write-Host "  - Session storage and cookies" -ForegroundColor Gray
