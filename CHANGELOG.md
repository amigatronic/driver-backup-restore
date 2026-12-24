# Changelog

## [1.0.0] - 2026-12-24
### Added
- PowerShell implementation with a batch launcher
- Unattended mode and exit codes
- Timestamped backups with CSV inventory, JSON metadata and logs
- Architecture check and restore point attempt before restore
### Changed
- DISM and PnPUtil results are checked before reporting success
- Reboot is requested only after user confirmation
