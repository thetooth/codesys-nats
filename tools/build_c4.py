"""Build the CODESYS 4 source library from the repository's Structured Text."""
import argparse
from pathlib import Path
import shutil
import subprocess

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
EXTENSIONS = {"FUNCTION": "fn.st", "FUNCTION_BLOCK": "fb.st", "METHOD": "meth.st"}


def generate(output):
    files = {}
    for path in sorted((ROOT / "src").rglob("*.st")):
        declaration, marker, body = path.read_text(encoding="utf-8").partition("// IMPLEMENTATION\n")
        kind = declaration.split()[0]
        folder = output
        if kind == "TYPE":
            extension = "struct" if "END_STRUCT" in declaration else "enum"
            content = declaration
        else:
            if not marker:
                raise ValueError(f"Missing implementation marker in {path}")
            extension = EXTENSIONS[kind]
            if kind == "METHOD":
                folder = output / (path.parent.name + ".fb.st^")
            content = declaration + "\n" + body.rstrip() + "\nEND_" + kind + "\n"
        files[folder / f"{path.stem}.{extension}"] = content

    # Remove obsolete generated objects, not user files or the dependency cache.
    for pattern in ("*.fn.st", "*.fb.st", "*.enum", "*.struct", "*.fb.st^/*.meth.st"):
        for path in output.glob(pattern):
            if path not in files:
                path.unlink()
    for path, content in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
    for manifest in (TOOLS / "c4").glob("*.json"):
        shutil.copyfile(manifest, output / manifest.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "dist" / "Nats.fbslib",
                        help="generated .fbslib directory")
    parser.add_argument("--cli", default=shutil.which("c4-cli") or
                        "C:/Program Files/CODESYS-4/c4-cli.exe")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.suffix != ".fbslib":
        parser.error("--output must be a generated .fbslib directory")
    generate(output)
    for command in ("restore", "check"):
        subprocess.run([args.cli, "library", command, "--project", str(output)], check=True)


if __name__ == "__main__":
    main()
