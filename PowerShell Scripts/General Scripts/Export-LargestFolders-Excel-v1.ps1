# -----------------------------------------------
# Export-LargestFolders-Excel-v1.ps1
# Created By: Kent Fulton
# Last Edited: 11-13-2026
# -----------------------------------------------
# Calculates the size of all folders beneath the
# specified path and exports the results to a CSV
# file sorted from largest to smallest.
# -----------------------------------------------
# DISCLAIMER: See LICENSE and DISCLAIMER.md in the root of this repository.
# -----------------------------------------------
# This script is provided "as-is" without any warranties, guarantees,
# or assurances of any kind. Use of this script is at your own risk.
#
# The author assumes no responsibility or liability for any direct,
# indirect, incidental, consequential, or punitive damages resulting
# from the use, misuse, or inability to use this script.
#
# It is the user's responsibility to review, test, and validate the
# script in a safe environment before deploying it in production.
#
# By using this script, you acknowledge that you understand and accept
# these terms. If you do not agree, do not use this script.
# -----------------------------------------------
$Root = "C:\Users\"

$ComputerName = $env:COMPUTERNAME
$Volume = (Get-Item $Root).PSDrive.Name
$DateStamp = Get-Date -Format "yyyyMMdd"

$DownloadsPath = Join-Path $env:USERPROFILE "Downloads"
$OutputFile = Join-Path $DownloadsPath `
    "${ComputerName}_${Volume}_${DateStamp}_FolderSizes.csv"

Write-Host "Scanning $Root"
Write-Host "Output File: $OutputFile"
Write-Host ""

$Folders = Get-ChildItem -Path $Root -Directory -Recurse -ErrorAction SilentlyContinue
$TotalFolders = $Folders.Count
$Counter = 0

$Results = foreach ($Folder in $Folders) {

    $Counter++

    $PercentComplete = [math]::Round(($Counter / $TotalFolders) * 100, 0)

    Write-Progress `
        -Activity "Scanning Folders" `
        -Status "Processing $($Folder.FullName) ($Counter of $TotalFolders)" `
        -PercentComplete $PercentComplete

    try {

        $Size = (
            Get-ChildItem -Path $Folder.FullName -File -Recurse -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum
        ).Sum

        if (-not $Size) {
            $Size = 0
        }

        $SizeTB = [math]::Round(($Size / 1TB), 2)
        $SizeGB = [math]::Round(($Size / 1GB), 2)
        $SizeMB = [math]::Round(($Size / 1MB), 2)

        Write-Host ("[{0}/{1}] {2} - {3:N2} GB" -f `
            $Counter,
            $TotalFolders,
            $Folder.FullName,
            $SizeGB)

        [PSCustomObject]@{
            ComputerName = $ComputerName
            Volume       = $Volume
            Folder       = $Folder.FullName
            SizeTB       = $SizeTB
            SizeGB       = $SizeGB
            SizeMB       = $SizeMB
        }
    }
    catch {
        Write-Warning "Failed to process $($Folder.FullName)"
    }
}

Write-Progress -Activity "Scanning Folders" -Completed

$Results |
    Sort-Object SizeGB -Descending |
    Export-Csv -Path $OutputFile -NoTypeInformation

Write-Host ""
Write-Host "Scan Complete"
Write-Host "Report Saved To: $OutputFile"
