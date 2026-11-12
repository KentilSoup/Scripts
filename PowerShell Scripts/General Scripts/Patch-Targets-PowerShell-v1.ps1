# --------------------------------------------------------------------
# Patch-Targets-PowerShell-v1.ps1
# Created By: Kent Fulton
# Last Edited: 11-12-2026
# --------------------------------------------------------------------
# Purpose:
#   Upgrade PowerShell 7 to version 7.6.10 on one or more remote servers.
#
# Functionality:
#   - Validates target server connectivity.
#   - Copies the PowerShell 7.6.10 installer to each target server.
#   - Performs a silent in-place upgrade with no reboot required.
#   - Verifies the installed PowerShell version after installation.
#   - Removes installation files upon completion.
#   - Records success, failure, and version information for each server.
#   - Exports execution results to the current user's Downloads folder.
#
# Requirements:
#   - Administrative access to target servers.
#   - PowerShell Remoting (WinRM) enabled.
#   - Network access to administrative shares.
#
# Verification:
#   & "C:\Program Files\PowerShell\7\pwsh.exe" --version
# --------------------------------------------------------------------
# DISCLAIMER: See LICENSE and DISCLAIMER.md in the root of this repository.
# ---------------------------------------------------------------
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
# ---------------------------------------------------------------

$Servers = @(
    "SERVER01",
    "SERVER02"
)

$SourceMsi = "\\SERVERNAME\C$\_Installs\PowerShell-7.6.10-win-x64.msi"
$LocalMsi  = "C:\Temp\PowerShell-7.6.10-win-x64.msi"
$TargetVersion = [Version]"7.6.10"

$Results = foreach ($Server in $Servers)
{
    Write-Host "Processing $Server..." -ForegroundColor Cyan

    try
    {
        if (-not (Test-Connection -ComputerName $Server -Count 1 -Quiet))
        {
            [PSCustomObject]@{
                Server        = $Server
                ExitCode      = ""
                BeforeVersion = ""
                AfterVersion  = ""
                Status        = "Offline"
            }
            continue
        }

        $Session = New-PSSession -ComputerName $Server

        Invoke-Command -Session $Session -ScriptBlock {
            New-Item -Path "C:\Temp" -ItemType Directory -Force | Out-Null
        }

        $BeforeVersion = Invoke-Command -Session $Session -ScriptBlock {
            if (Test-Path "C:\Program Files\PowerShell\7\pwsh.exe")
            {
                (& "C:\Program Files\PowerShell\7\pwsh.exe" --version).Replace('PowerShell ','')
            }
            else
            {
                ""
            }
        }

        if ($BeforeVersion)
        {
            if ([Version]$BeforeVersion -ge $TargetVersion)
            {
                Remove-PSSession $Session

                [PSCustomObject]@{
                    Server        = $Server
                    ExitCode      = ""
                    BeforeVersion = $BeforeVersion
                    AfterVersion  = $BeforeVersion
                    Status        = "Already Compliant"
                }

                continue
            }
        }

        Copy-Item `

            -Path $SourceMsi `

            -Destination $LocalMsi `

            -ToSession $Session `

            -Force

        $ExitCode = Invoke-Command -Session $Session -ScriptBlock {

            $Process = Start-Process `

                -FilePath "msiexec.exe" `

                -ArgumentList '/i "C:\Temp\PowerShell-7.6.10-win-x64.msi" /qn /norestart' `

                -Wait `

                -PassThru

            $Process.ExitCode
        }

        Start-Sleep -Seconds 5

        $AfterVersion = Invoke-Command -Session $Session -ScriptBlock {
            (& "C:\Program Files\PowerShell\7\pwsh.exe" --version).Replace('PowerShell ','')
        }

        Invoke-Command -Session $Session -ScriptBlock {
            Remove-Item "C:\Temp\PowerShell-7.6.10-win-x64.msi" -Force -ErrorAction SilentlyContinue
        }

        Remove-PSSession $Session

        [PSCustomObject]@{
            Server        = $Server
            ExitCode      = $ExitCode
            BeforeVersion = $BeforeVersion
            AfterVersion  = $AfterVersion
            Status        = if (($ExitCode -eq 0) -and ([Version]$AfterVersion -ge $TargetVersion))
                            {
                                "Success"
                            }
                            else
                            {
                                "Verification Failed"
                            }
        }
    }
    catch
    {
        if ($Session)
        {
            Remove-PSSession $Session -ErrorAction SilentlyContinue
        }

        [PSCustomObject]@{
            Server        = $Server
            ExitCode      = ""
            BeforeVersion = ""
            AfterVersion  = ""
            Status        = $_.Exception.Message
        }
    }
}

$CsvFile = Join-Path $HOME "Downloads\PowerShell_Upgrade_Results.csv"

$Results | Sort-Object Server | Format-Table -AutoSize
$Results | Sort-Object Server | Export-Csv $CsvFile -NoTypeInformation

Write-Host ""
Write-Host "Results saved to: $CsvFile" -ForegroundColor Green
Write-Host "Completed at: $(Get-Date)" -ForegroundColor Green
