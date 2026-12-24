# Contributing

1. Open an issue describing the bug or proposal.
2. Fork the repository and create a branch.
3. Keep the code compatible with Windows PowerShell 5.1 and Windows 10.
4. Use English only, ASCII in scripts, CRLF line endings.
5. Use only built-in or free tools.
6. Test backup and restore, preferably in a virtual machine, and describe the test in the pull request.

To rebuild the manual:
```bat
py -m pip install reportlab
py tools\build_manual.py
```
