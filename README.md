# TechRunbook PowerShell Diagnostics

Free, **read-only** PowerShell scripts for the Active Directory and DNS
problems that break logons at 9 a.m. Each script only reads — event logs,
DNS records, clocks — and changes nothing on your domain.

From [TechRunbook](https://techrunbook.in) — practical Windows Server,
VMware, Hyper-V, Azure and PowerShell runbooks by Bilal Khan.

## Scripts

| Script | What it answers | Learn more |
|---|---|---|
| [`Find-AccountLockoutSource.ps1`](scripts/Find-AccountLockoutSource.ps1) | Which computer keeps locking out this account? Reads Event 4740 on the PDC Emulator and counts lockouts per caller computer. | [Video: Account Keeps Locking Out? Find the Source (Event 4740)](https://youtu.be/ShgEea3e3XQ) |
| [`Test-ADSRVRecords.ps1`](scripts/Test-ADSRVRecords.ps1) | Can clients actually find a domain controller? Checks LDAP/Kerberos/kpasswd/GC SRV records and flags records pointing at retired DCs. | [Guide: Windows Server DNS Troubleshooting Checklist](https://techrunbook.in/articles/windows-server-dns-troubleshooting.html) · [Video: DNS Breaks Everything](https://youtu.be/Gd7C8qH1MhI) |
| [`Test-KerberosClockSkew.ps1`](scripts/Test-KerberosClockSkew.ps1) | Is this clock inside Kerberos tolerance? Compares computer time against a DC and reports skew in seconds (5-minute default). | [TechRunbook runbooks](https://techrunbook.in) |

## Quick start

```powershell
# Which machine is locking out jdoe?
.\scripts\Find-AccountLockoutSource.ps1 -Identity jdoe -HoursBack 72

# Are the AD SRV records healthy (optionally ask a specific DNS server)?
.\scripts\Test-ADSRVRecords.ps1 -DomainName contoso.com -DnsServer 10.0.0.10

# Is this PC's clock inside Kerberos tolerance vs. the DC?
.\scripts\Test-KerberosClockSkew.ps1 -ComputerName PC01,PC02 -DomainController DC01
```

Run `Get-Help .\scripts\<ScriptName>.ps1 -Full` for parameters and examples.

## Requirements & safety

- Windows PowerShell 5.1 or PowerShell 7 on Windows.
- `Find-AccountLockoutSource.ps1` needs rights to read the Security log on
  the PDC Emulator (Domain Admins or delegated event-log readers), and the
  ActiveDirectory module — or pass `-DomainController` explicitly.
- `Test-ADSRVRecords.ps1` needs the DnsClient module (`Resolve-DnsName`),
  included with Windows.
- `Test-KerberosClockSkew.ps1` uses WinRM (`Invoke-Command`) to read remote
  clocks; the script prints a `w32tm stripchart` fallback when WinRM is off.
- **Read-only by design:** no account unlocks, no DNS edits, no clock
  changes. Review any script before running it in production — including
  these.

## More runbooks

100+ free troubleshooting guides at **[techrunbook.in](https://techrunbook.in)**,
plus a daily 60-second fix on YouTube and
[Instagram](https://www.instagram.com/techrunbook/).

## See also

[PowerShell-IT-Admin-Toolkit](https://github.com/techrunbook/PowerShell-IT-Admin-Toolkit) — read-only reports for Windows Server, VMware, Hyper-V, Azure and MABS.

## License

MIT — see [LICENSE](LICENSE). Use them, fork them, improve them; a link back
to TechRunbook is appreciated but not required.
