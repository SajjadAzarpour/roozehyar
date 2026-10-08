"""Capture native device pixels without navigating or editing the screenshot."""
import hashlib
import subprocess
import sys
from pathlib import Path

adb = r'C:\Users\PC\AppData\Local\Android\sdk\platform-tools\adb.exe'
destination = Path(sys.argv[1])
if destination.exists():
    raise SystemExit(f'Refusing to overwrite {destination}')
result = subprocess.run([adb, '-s', 'cd9a2de4', 'exec-out', 'screencap', '-p'], capture_output=True, check=True)
if not result.stdout.startswith(b'\x89PNG\r\n\x1a\n'):
    raise SystemExit('Device did not return PNG pixels')
destination.write_bytes(result.stdout)
print(f'Saved {destination}; {len(result.stdout)} bytes; SHA256 {hashlib.sha256(result.stdout).hexdigest()}')
