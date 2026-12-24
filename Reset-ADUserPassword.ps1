<#
.SYNOPSIS
    Resets an AD user's password to a random temporary password.

.DESCRIPTION
    Creates a random 14 character temporary password, sets it on the account,
    makes the user change it at the next logon, and unlocks the account if it
    is locked. The temporary password is shown once on the screen and is not
    saved anywhere.

    Before you use this for a real user, always confirm who is asking for the reset
    (for example, by calling their known phone number or asking their manager).

.PARAMETER Username
    The user's logon name (SamAccountName), for example "tunde.bello".

.EXAMPLE
    .\Reset-ADUserPassword.ps1 -Username tunde.bello -WhatIf

.EXAMPLE
    .\Reset-ADUserPassword.ps1 -Username tunde.bello
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$Username
)

if (-not (Get-Command Set-ADAccountPassword -ErrorAction SilentlyContinue)) {
    throw "The ActiveDirectory module is not available. Install RSAT or run this on a domain controller."
}

# Picks a random number from 0 to ($max - 1) using the secure random generator
function Get-RandomIndex {
    param([int]$Max)
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $bytes = New-Object byte[] 4
    $limit = [uint64]4294967296 - ([uint64]4294967296 % [uint64]$Max)
    do {
        $rng.GetBytes($bytes)
        $value = [uint64][BitConverter]::ToUInt32($bytes, 0)
    } while ($value -ge $limit)
    $rng.Dispose()
    return [int]($value % [uint64]$Max)
}

function New-TemporaryPassword {
    param([int]$Length = 14)

    # Letters and numbers that look alike (l, I, O, 0, 1) are left out so it is easy to read out
    $upper   = 'ABCDEFGHJKLMNPQRSTUVWXYZ'.ToCharArray()
    $lower   = 'abcdefghijkmnpqrstuvwxyz'.ToCharArray()
    $digits  = '23456789'.ToCharArray()
    $symbols = '!@#$%&*?'.ToCharArray()
    $all     = $upper + $lower + $digits + $symbols

    # At least one character from each group, then fill the rest
    $chars = @(
        $upper[(Get-RandomIndex $upper.Length)],
        $lower[(Get-RandomIndex $lower.Length)],
        $digits[(Get-RandomIndex $digits.Length)],
        $symbols[(Get-RandomIndex $symbols.Length)]
    )
    while ($chars.Count -lt $Length) {
        $chars += $all[(Get-RandomIndex $all.Length)]
    }

    # Shuffle so the first four characters are not always in the same order
    for ($i = $chars.Count - 1; $i -gt 0; $i--) {
        $j = Get-RandomIndex ($i + 1)
        $temp = $chars[$i]; $chars[$i] = $chars[$j]; $chars[$j] = $temp
    }
    return -join $chars
}

try {
    $user = Get-ADUser -Identity $Username -Properties LockedOut -ErrorAction Stop
}
catch {
    Write-Error "User '$Username' was not found in Active Directory."
    return
}

if ($PSCmdlet.ShouldProcess($Username, "Reset password and require a change at next logon")) {
    $plain  = New-TemporaryPassword
    $secure = ConvertTo-SecureString -String $plain -AsPlainText -Force

    Set-ADAccountPassword -Identity $user -Reset -NewPassword $secure
    Set-ADUser -Identity $user -ChangePasswordAtLogon $true

    if ($user.LockedOut) {
        Unlock-ADAccount -Identity $user
        Write-Host "The account was locked. It has been unlocked."
    }

    Write-Host ""
    Write-Host "Password reset for: $Username" -ForegroundColor Green
    Write-Host "Temporary password: $plain"
    Write-Host "The user must change it at the next logon."
    Write-Host "Share it securely. It is not saved anywhere, so note it now."
}
