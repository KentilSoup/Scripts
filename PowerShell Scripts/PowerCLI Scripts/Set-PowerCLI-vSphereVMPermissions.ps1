# -----------------------------------------------------------------
# Set-vSphereVMPermissions.ps1
# Created By: Kent Fulton
# Last Edited: 12-14-2026
# -----------------------------------------------------------------
# DISCLAIMER: See LICENSE and DISCLAIMER.md in the root of this repository.
# -----------------------------------------------------------------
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
# -----------------------------------------------------------------
# DESCRIPTION:
# Assigns an existing vSphere role to a specified group
# on a list of virtual machines using VMware PowerCLI.
#
# FUNCTIONALITY:
# - Connects to the specified vCenter Server.
# - Verifies the specified vSphere role exists.
# - Locates each VM using its exact name.
# - Checks existing permissions before making changes.
# - Skips VMs where the correct permission already exists.
# - Adds missing group permissions without propagation.
# - Verifies newly assigned permissions against vCenter.
# - Displays color-coded results and a final summary.
# - Supports WhatIf mode for safe testing.
#
# SAFETY / LIMITATIONS:
# - Does NOT remove or overwrite existing permissions.
# - Does NOT modify or create roles or groups.
# - Does NOT propagate permissions to child objects.
# - Does NOT modify inherited permissions.
# - Does NOT change VM configuration or power state.
# - Does NOT perform snapshot operations.
# - Does NOT validate the privileges within the role.
# - Does NOT test actual user or group access.
# - Only supports assigning permissions to groups.
# - Requires unique VM names within the target vCenter.
#
# CONFIGURATION:
# Update $VCenter, $Group, $RoleName, and $VMNames.
# Set $WhatIfMode = $true to preview without changes.
# Set $WhatIfMode = $false to apply permissions.
#
# REQUIREMENTS:
# - VMware PowerCLI
# - Appropriate vCenter permissions
# - Existing vSphere role and group
#
# -----------------------------------------------------------------

$VCenter = "vSphere.domain.com"
$Group = "vsphere.local\Group"
$RoleName = "vSphere Role"

# SAFETY SWITCH
# True = Preview only
# False = Apply permissions
$WhatIfMode = $true

# TARGET VMs
$VMNames = @(
    "TARGET-VM-01"
)

# Connect to vCenter
$VIServer = Connect-VIServer -Server $VCenter -ErrorAction Stop

try {

    # Verify role exists
    $Role = Get-VIRole -Name $RoleName -Server $VIServer -ErrorAction Stop

    if (-not $Role) {
        throw "Role not found: $RoleName"
    }

    $Verified = 0
    $Skipped = 0
    $Failed = 0
    $Preview = 0

    Write-Host ""
    Write-Host "GIS SNAPSHOT PERMISSION UPDATE" -ForegroundColor Cyan
    Write-Host "----------------------------------------"
    Write-Host "vCenter: $VCenter"
    Write-Host "Group:   $Group"
    Write-Host "Role:    $RoleName"
    Write-Host "WhatIf:  $WhatIfMode"
    Write-Host "----------------------------------------"
    Write-Host ""

    foreach ($VMName in $VMNames) {

        try {

            # Find VM
            $VM = @(Get-VM -Name $VMName -Server $VIServer -ErrorAction Stop |
                Where-Object { $_.Name -eq $VMName })

            if ($VM.Count -ne 1) {
                throw "VM missing or duplicate"
            }

            # Check existing permissions
            $Existing = @(Get-VIPermission -Entity $VM[0] -Server $VIServer -ErrorAction Stop |
                Where-Object {
                    $_.Principal -eq $Group -and
                    $_.IsGroup -eq $true
                })

            # Verify existing permission settings
            $Correct = @($Existing | Where-Object {
                $_.Role -eq $RoleName -and
                $_.Propagate -eq $false
            })

            if ($Correct.Count -gt 0 -and $Existing.Count -eq $Correct.Count) {
                Write-Host "[SKIPPED]  $VMName - Permission already correct" -ForegroundColor Yellow
                $Skipped++
                continue
            }

            # Do not overwrite existing permissions
            if ($Existing.Count -gt 0) {
                Write-Host "[FAILED]   $VMName - Existing permission differs" -ForegroundColor Red
                $Failed++
                continue
            }

            # Preview mode
            if ($WhatIfMode) {
                Write-Host "[WHATIF]   $VMName - Would add permission" -ForegroundColor Cyan
                $Preview++
                continue
            }

            # Apply permission
            $null = New-VIPermission `
                -Entity $VM[0] `
                -Principal $Group `
                -Role $Role `
                -Propagate:$false `
                -Server $VIServer `
                -ErrorAction Stop

            # Read permissions back from vCenter
            $Check = @(Get-VIPermission -Entity $VM[0] -Server $VIServer -ErrorAction Stop |
                Where-Object {
                    $_.Principal -eq $Group -and
                    $_.IsGroup -eq $true -and
                    $_.Role -eq $RoleName -and
                    $_.Propagate -eq $false
                })

            if ($Check.Count -gt 0) {
                Write-Host "[VERIFIED] $VMName - Permission confirmed" -ForegroundColor Green
                $Verified++
            }
            else {
                Write-Host "[FAILED]   $VMName - Verification failed" -ForegroundColor Red
                $Failed++
            }

        }
        catch {
            Write-Host "[FAILED]   $VMName - $($_.Exception.Message)" -ForegroundColor Red
            $Failed++
        }
    }

    # Summary
    Write-Host ""
    Write-Host "----------------------------------------"
    Write-Host "SUMMARY" -ForegroundColor Cyan
    Write-Host "----------------------------------------"
    Write-Host "Verified: $Verified" -ForegroundColor Green
    Write-Host "Skipped:  $Skipped" -ForegroundColor Yellow
    Write-Host "Preview:  $Preview" -ForegroundColor Cyan
    Write-Host "Failed:   $Failed" -ForegroundColor Red
    Write-Host "----------------------------------------"

}
finally {
    Disconnect-VIServer -Server $VIServer -Confirm:$false
}
