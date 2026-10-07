# -----------------------------------------------
# Export-AD-SpecifiedManagedByComputers-v1.ps1
# Created By: Kent Fulton
# Last Edited: 10-07-2026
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

<#
DESCRIPTION
Exports all Active Directory computer objects whose
"Managed By" attribute is assigned to the specified
AD object (Group, User, Service Account, etc.).

This script is READ-ONLY and does not modify
Active Directory in any way.

OUTPUT
- Computer Name
- DNS Name
- IPv4 Address
- Operating System
- OS Version
- Managed By
- Created Date
- Last Logon Date
- Enabled
- Object (Distinguished Name)
- Description

REQUIREMENTS
- Active Directory PowerShell Module
- Domain connectivity
- Read permissions to Active Directory
#>

Import-Module ActiveDirectory

# =====================================================
# EDIT THIS VALUE BEFORE RUNNING
# =====================================================
$ManagedByName = "EXAMPLE-GROUP-OR-USER"

# =====================================================
# Locate the AD Object
# =====================================================
$ManagedByObject = Get-ADObject `
    -Filter "Name -eq '$ManagedByName'" `
    -Properties DistinguishedName

if (-not $ManagedByObject)
{
    Write-Error "Could not find AD object named '$ManagedByName'."
    return
}

# =====================================================
# Retrieve Computers Managed By This Object
# =====================================================
$Computers = Get-ADComputer `
    -Filter "ManagedBy -eq '$($ManagedByObject.DistinguishedName)'" `
    -Properties DNSHostName,
                IPv4Address,
                OperatingSystem,
                OperatingSystemVersion,
                Description,
                ManagedBy,
                WhenCreated,
                LastLogonDate,
                Enabled

# =====================================================
# Create Safe Export File Name
# =====================================================
$SafeName = $ManagedByName -replace '[\\/:*?"<>|]', '_'

$OutputFile = Join-Path `
    $env:USERPROFILE `
    "Downloads\ManagedBy_$SafeName`_$(Get-Date -Format 'yyyy-MM-dd').csv"

# =====================================================
# Export Results
# =====================================================
$Computers |
    Sort-Object Name |
    Select-Object `
        @{Name = 'Computer Name'; Expression = {$_.Name}},
        @{Name = 'DNS Name'; Expression = {$_.DNSHostName}},
        @{Name = 'IPv4 Address'; Expression = {$_.IPv4Address}},
        @{Name = 'Operating System'; Expression = {$_.OperatingSystem}},
        @{Name = 'OS Version'; Expression = {$_.OperatingSystemVersion}},
        @{Name = 'Managed By'; Expression = {$ManagedByName}},
        @{Name = 'Created Date'; Expression = {$_.WhenCreated}},
        @{Name = 'Last Logon Date'; Expression = {$_.LastLogonDate}},
        @{Name = 'Enabled'; Expression = {$_.Enabled}},
        @{Name = 'Object'; Expression = {$_.DistinguishedName}},
        @{Name = 'Description'; Expression = {$_.Description}} |
    Export-Csv `
        -Path $OutputFile `
        -NoTypeInformation `
        -Encoding UTF8

# =====================================================
# Display Summary
# =====================================================
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Export Complete" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Managed By : $ManagedByName"
Write-Host "Computers  : $($Computers.Count)"
Write-Host "Output File: $OutputFile"
Write-Host "========================================" -ForegroundColor Cyan
