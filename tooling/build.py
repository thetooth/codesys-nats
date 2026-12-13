"""Build the CODESYS 3 compiled library from the CODESYS 4 source project."""

import argparse
from pathlib import Path
import shutil
import subprocess
from uuid import uuid4


ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "Nats.fbslib"
ARTIFACT = ROOT / "dist" / "Nats.compiled-library-v3"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", help="path to c4-cli")
    parser.add_argument("--compiler-version", default="3.5.19.0",
                        help="CODESYS compiler target (default: %(default)s)")
    args = parser.parse_args()

    cli = args.cli or shutil.which("c4-cli")
    if cli is None:
        installed_cli = Path("C:/Program Files/CODESYS-4/c4-cli.exe")
        if not installed_cli.is_file():
            parser.error("c4-cli was not found. Add it to PATH or pass --cli.")
        cli = str(installed_cli)

    subprocess.run([cli, "library", "restore", "--project", str(PROJECT)], check=True)
    subprocess.run([cli, "library", "check", "--project", str(PROJECT)], check=True)
    ARTIFACT.parent.mkdir(exist_ok=True)
    output = ARTIFACT.with_name(f".{ARTIFACT.stem}-{uuid4().hex}{ARTIFACT.suffix}")
    try:
        subprocess.run([cli, "library", "save-compiled", str(output),
                        "--project", str(PROJECT),
                        "--compiler-version", args.compiler_version], check=True)
        output.replace(ARTIFACT)
    finally:
        output.unlink(missing_ok=True)
    print("Built {}".format(ARTIFACT))


if __name__ == "__main__":
    main()
