<#
.SYNOPSIS
    Lists enabled AD users who have not logged on for a number of days.

.DESCRIPTION
    Finds enabled user accounts whose last logon is older than the limit (or who
    have never logged on). The report is shown on screen and saved as a CSV file.
    The script only reads from Active Directory. It does not disable or change anything.

    Note: LastLogonDate is not updated on every logon (it can be up to about 14 days
    behind), so use a limit of 30 days or more.

.PARAMETER DaysInactive
    How many days without a logon counts as inactive. The default is 90.

.PARAMETER OutputPath
    Where to save the CSV report. The default is a file with today's date in the current folder.

.EXAMPLE
    .\Get-InactiveADUsers.ps1

.EXAMPLE
    .\Get-InactiveADUsers.ps1 -DaysInactive 60 -OutputPath C:\Reports\inactive.csv
#>

[CmdletBinding()]
param(
    [ValidateRange(1, 3650)]
    [int]$DaysInactive = 90,

    [string]$OutputPath = ".\inactive_users_$(Get-Date -Format 'yyyy-MM-dd').csv"
)

if (-not (Get-Command Get-ADUser -ErrorAction SilentlyContinue)) {
    throw "The ActiveDirectory module is not available. Install RSAT or run this on a domain controller."
}

$cutoff = (Get-Date).AddDays(-$DaysInactive)

$users = Get-ADUser -Filter 'Enabled -eq $true' -Properties LastLogonDate, WhenCreated, Department, Title

# Skip accounts that were created after the cutoff date, because new accounts have not had time to log on
$inactive = $users |
    Where-Object { $_.WhenCreated -lt $cutoff } |
    Where-Object { -not $_.LastLogonDate -or $_.LastLogonDate -lt $cutoff } |
    ForEach-Object {
        if ($_.LastLogonDate) {
            $lastLogon = $_.LastLogonDate.ToString('yyyy-MM-dd')
            $days = [int]((Get-Date) - $_.LastLogonDate).TotalDays
        }
        else {
            $lastLogon = 'Never'
            $days = ''
        }
        [PSCustomObject]@{
            Name           = $_.Name
            Username       = $_.SamAccountName
            Department     = $_.Department
            Title          = $_.Title
            LastLogon      = $lastLogon
            DaysSinceLogon = $days
        }
    } |
    Sort-Object Username

if (-not $inactive) {
    Write-Host "No enabled users have been inactive for more than $DaysInactive days."
    return
}

$inactive | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
$inactive | Export-Csv -Path $OutputPath -NoTypeInformation

Write-Host ""
Write-Host "Found $(@($inactive).Count) inactive user(s). Report saved to: $OutputPath"
