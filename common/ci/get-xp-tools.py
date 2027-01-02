# /// script
# requires-python = ">=3.10"
# ///
"""Gets the compiler, the libraries and the SDK that build for Windows XP, without an installer.

    python common/ci/get-xp-tools.py <folder>
    set XP_TOOLS=<folder>      (for cmake/windows-xp.cmake)

Runs on Windows, and does nothing when the folder is already complete. xp-tools.json lists the packages in fixed versions.
They come from Microsoft's servers, and the licence terms of the Visual Studio Build Tools apply.
"""

import concurrent.futures
import hashlib
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile

LIST = pathlib.Path(__file__).with_name("xp-tools.json")


def download(file, folder):
    with urllib.request.urlopen(file["url"], timeout=120) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != file["sha256"]:
        raise SystemExit(f"error: {file['name']} has another checksum than in {LIST.name}")
    (folder / file["name"]).write_bytes(data)


def unpack(package, folder, target):
    for file in folder.iterdir():
        if file.suffix == ".vsix":
            with zipfile.ZipFile(file) as archive:
                for name in archive.namelist():
                    if name.startswith("Contents/"):
                        archive.extract(name, target)
        elif file.suffix == ".msi":
            # Only unpacks the files, and finds its .cab files next to it.
            command = ["msiexec", "/a", str(file), "/qn", f"TARGETDIR={target / 'msi' / package['package']}"]
            subprocess.run(command, check=True)


def main(folder):
    folder = pathlib.Path(folder).resolve()
    # Another list, or another version of this script, fills the folder again.
    wanted = hashlib.sha256(LIST.read_bytes() + pathlib.Path(__file__).read_bytes()).hexdigest()
    complete = folder / "complete.txt"
    if complete.exists() and complete.read_text(encoding="utf-8") == wanted:
        print(f"{folder} is complete")
        return
    if folder.exists():
        shutil.rmtree(folder)  # fails while mspdbsrv.exe of a build still runs from it
    packages = json.loads(LIST.read_text(encoding="utf-8"))
    with tempfile.TemporaryDirectory() as temporary, concurrent.futures.ThreadPoolExecutor(8) as pool:
        jobs = []
        for package in packages:
            part = pathlib.Path(temporary) / package["package"]
            part.mkdir()
            jobs += [pool.submit(download, file, part) for file in package["files"]]
        for job in jobs:
            job.result()
        for package in packages:
            unpack(package, pathlib.Path(temporary) / package["package"], folder)
    # The compiler for x86 shares these files with the one for x64, and otherwise finds them only through PATH.
    (compilers,) = folder.glob("Contents/VC/Tools/MSVC/*/bin/Hostx64")
    for file in (compilers / "x64").iterdir():
        if file.is_file() and not (compilers / "x86" / file.name).exists():
            shutil.copy2(file, compilers / "x86")
    complete.write_text(wanted, encoding="utf-8", newline="\n")
    print(f"{folder} has the tools for Windows XP")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
