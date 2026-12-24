# PowerShell-AD-Toolkit

PowerShell scripts for common Active Directory tasks that an IT support team does often: creating users, finding inactive accounts and resetting passwords.

I am building these while practising PowerShell and Active Directory administration. The names in `sample_users.csv` are made up.

## Scripts

### 1. Create users from a CSV file ([New-BulkADUsers.ps1](New-BulkADUsers.ps1))

Creates one AD user for each row of a CSV file (see [sample_users.csv](sample_users.csv)).

- Builds the username as `firstname.lastname` and keeps it within the 20 character limit
- Skips users that already exist and rows with a missing name
- Makes every new user change the password at the first logon
- Supports `-WhatIf`, so you can see what it would do before it changes anything

    .\New-BulkADUsers.ps1 -CsvPath .\sample_users.csv -OuPath "OU=Staff,DC=example,DC=com" -UpnSuffix "example.com" -WhatIf

### 2. Find inactive users ([Get-InactiveADUsers.ps1](Get-InactiveADUsers.ps1))

Lists enabled users who have not logged on for a number of days (90 by default) or have never logged on. It shows the list on screen and saves a CSV report. It only reads from Active Directory and never changes anything. New accounts that are younger than the limit are left out.

    .\Get-InactiveADUsers.ps1 -DaysInactive 60

### 3. Reset a password ([Reset-ADUserPassword.ps1](Reset-ADUserPassword.ps1))

Sets a random 14 character temporary password, makes the user change it at the next logon, and unlocks the account if it was locked. The password is shown once on the screen and is not saved anywhere. It supports `-WhatIf`.

    .\Reset-ADUserPassword.ps1 -Username tunde.bello -WhatIf

Always confirm who is asking for the reset before you use it on a real account.

## What you need

- A Windows computer joined to the domain, or a domain controller
- The Active Directory PowerShell module (it comes with RSAT, the Remote Server Administration Tools)
- An account that has permission to do these tasks in your domain

If Windows blocks the script, you can allow scripts for the current window only:

    Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned

## How I tested it

I do not have a real domain, so I tested in PowerShell 7.4 with stand-in versions of the AD commands (`Get-ADUser`, `New-ADUser` and so on). I checked these cases:

- A `-WhatIf` run creates nothing
- A normal run creates the users, and a second run skips them
- Empty names, very long names and special characters are handled
- The inactive report includes users who never logged on and leaves out new, disabled and recently active users
- The password reset unlocks locked accounts and shows a clear error for unknown users
- 200 generated passwords all had 14 characters with upper case, lower case, a number and a symbol

I have not run these scripts against a real Active Directory domain yet. **Test them in a lab or with `-WhatIf` before you use them on real accounts.**

## What I learned

- Writing PowerShell scripts with parameters, help text and `-WhatIf` support
- Reading CSV files and building objects and reports
- Safe habits for admin scripts: check first, skip duplicates, never store passwords in files
- Testing a script without the real system by using stand-in commands

## Coming Soon

- A script to disable and move accounts from the inactive report
- A group membership report
