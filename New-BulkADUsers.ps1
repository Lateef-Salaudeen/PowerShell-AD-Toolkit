<#
.SYNOPSIS
    Creates Active Directory user accounts from a CSV file.

.DESCRIPTION
    Reads a CSV file with the columns FirstName, LastName, Department and Title,
    and creates one AD user for each row. The username is built as
    firstname.lastname (lower case). Users that already exist are skipped.
    Every new user must change the password at the first logon.

    Run it with -WhatIf first to see what it would do without changing anything.

.PARAMETER CsvPath
    Path to the CSV file (see sample_users.csv).

.PARAMETER OuPath
    The OU where the users are created, for example "OU=Staff,DC=example,DC=com".

.PARAMETER UpnSuffix
    The domain part of the user's logon name, for example "example.com".

.PARAMETER InitialPassword
    The starting password as a SecureString. If you leave it out, the script asks for it.

.EXAMPLE
    .\New-BulkADUsers.ps1 -CsvPath .\sample_users.csv -OuPath "OU=Staff,DC=example,DC=com" -UpnSuffix "example.com" -WhatIf

.EXAMPLE
    .\New-BulkADUsers.ps1 -CsvPath .\sample_users.csv -OuPath "OU=Staff,DC=example,DC=com" -UpnSuffix "example.com"
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$CsvPath,

    [Parameter(Mandatory = $true)]
    [string]$OuPath,

    [Parameter(Mandatory = $true)]
    [string]$UpnSuffix,

    [SecureString]$InitialPassword
)

# Stop early with a clear message if the AD tools are not installed
if (-not (Get-Command New-ADUser -ErrorAction SilentlyContinue)) {
    throw "The ActiveDirectory module is not available. Install RSAT or run this on a domain controller."
}

if (-not (Test-Path -Path $CsvPath)) {
    throw "CSV file not found: $CsvPath"
}

if (-not $InitialPassword) {
    $InitialPassword = Read-Host "Enter the initial password for the new users" -AsSecureString
}

$rows = Import-Csv -Path $CsvPath
$created = 0
$skipped = 0
$failed  = 0

foreach ($row in $rows) {
    $first = "$($row.FirstName)".Trim()
    $last  = "$($row.LastName)".Trim()

    if (-not $first -or -not $last) {
        Write-Warning "A row was skipped because the first name or last name is empty."
        $skipped++
        continue
    }

    # Build the username. Keep only safe characters. AD allows 20 characters at most.
    $sam = ("{0}.{1}" -f $first, $last).ToLower() -replace '[^a-z0-9._-]', ''
    if ($sam.Length -gt 20) {
        $sam = $sam.Substring(0, 20)
    }

    $existing = Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue
    if ($existing) {
        Write-Warning "User $sam already exists. Skipped."
        $skipped++
        continue
    }

    $params = @{
        Name                  = "$first $last"
        GivenName             = $first
        Surname               = $last
        SamAccountName        = $sam
        UserPrincipalName     = "$sam@$UpnSuffix"
        Path                  = $OuPath
        AccountPassword       = $InitialPassword
        ChangePasswordAtLogon = $true
        Enabled               = $true
    }
    if ("$($row.Department)".Trim()) { $params.Department = "$($row.Department)".Trim() }
    if ("$($row.Title)".Trim())      { $params.Title      = "$($row.Title)".Trim() }

    if ($PSCmdlet.ShouldProcess($sam, "Create AD user")) {
        try {
            New-ADUser @params -ErrorAction Stop
            Write-Host "Created: $sam" -ForegroundColor Green
            $created++
        }
        catch {
            Write-Warning "Could not create $sam. $($_.Exception.Message)"
            $failed++
        }
    }
}

Write-Host ""
Write-Host "Done. Created: $created   Skipped: $skipped   Failed: $failed"
if ($WhatIfPreference) {
    Write-Host "This was a -WhatIf run, so no changes were made."
}
