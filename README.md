# Driver Backup and Restore

Back up and restore third-party device drivers on **Windows 10** using only built-in tools (DISM, PnPUtil, PowerShell 5.1).

## Features
- Interactive menu and unattended command line
- Timestamped backup folders with inventory (`drivers.csv`), metadata (`backup-info.json`) and log
- Restore with architecture check, restore point attempt and log
- Automatic elevation and meaningful exit codes

## Quick start
1. Download and extract the repository.
2. Double-click `DriverBackupRestore.bat` and accept the UAC prompt.
3. Choose an option from the menu.

## Command line
```bat
DriverBackupRestore.bat -Action Backup -Path "E:\DriverBackups" -NoPause
DriverBackupRestore.bat -Action Restore -Path "E:\DriverBackups\Drivers_PC_20260101_120000"
DriverBackupRestore.bat -Action DeviceManager
```

| Exit code | Meaning |
|---|---|
| 0 | Success |
| 1 | Error |
| 2 | Cancelled |
| 3010 | Success, reboot required |

## Documentation
- [Installation](INSTALL.md)
- [User manual (PDF)](docs/User_Manual.pdf)
- [Contributing](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)

## Credits
Inspired by the batch script by [Matthew Wai](https://www.tenforums.com/members/matthew-wai.html), published in a
[TenForums tutorial](https://www.tenforums.com/tutorials/68426-backup-restore-device-drivers-windows-10-a.html).

## License
[MIT](LICENSE)
"# driver-backup-restore" 
