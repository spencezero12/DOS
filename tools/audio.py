"""Optional FFmpeg front end for short CC:Tweaked mono files."""
import argparse
import subprocess
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("source", type=Path)
parser.add_argument("target", type=Path)
parser.add_argument("--seconds", type=int, default=60)
args = parser.parse_args()
if not args.source.is_file() or args.target.suffix.lower() != ".dfpwm" or not 1 <= args.seconds <= 3600:
    parser.error("Supply a local input, a new .dfpwm output and 1-3600 seconds")
subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-n","-i",str(args.source.resolve()),
                "-vn","-t",str(args.seconds),"-ac","1","-ar","48000","-c:a","dfpwm","-f","dfpwm",
                str(args.target.resolve())], check=True)
print(f"{args.target.stat().st_size} bytes. Check free space with df before copying.")
