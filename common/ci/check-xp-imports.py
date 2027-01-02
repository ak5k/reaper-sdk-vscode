# /// script
# requires-python = ">=3.10"
# ///
"""Checks that a plug-in can load on Windows XP: check-xp-imports.py <plug-in>...

Each plug-in has to be marked for Windows 5.01 (x86) or 5.02 (x64), and may import only functions that this XP has.
xp-exports.txt lists them by DLL: those that XP SP3 for x86 and XP x64 SP2 both have, and those that only one has. It
comes from the DLLs on their installation discs:
check-xp-imports.py --list <folder with XP's DLLs for x86> <the same for x64>
"""

import pathlib
import struct
import sys

LIST = pathlib.Path(__file__).with_name("xp-exports.txt")


class PortableExecutable:
    def __init__(self, path):
        self.data = pathlib.Path(path).read_bytes()
        header = self.number("<I", 60)
        section_count, optional_size = self.number("<H", header + 6), self.number("<H", header + 20)
        optional = header + 24
        self.is_64_bit = self.number("<H", optional) == 0x20B
        self.windows = "{}.{:02}".format(*struct.unpack_from("<HH", self.data, optional + 48))
        self.directories = optional + (112 if self.is_64_bit else 96)
        self.sections = [
            struct.unpack_from("<IIII", self.data, optional + optional_size + 40 * i + 8) for i in range(section_count)
        ]

    def number(self, kind, offset):
        return struct.unpack_from(kind, self.data, offset)[0]

    def offset(self, address):
        for size, start, raw_size, raw in self.sections:
            if start <= address < start + max(size, raw_size):
                return address - start + raw
        raise ValueError(f"no section has the address {address:#x}")

    def text(self, address):
        start = self.offset(address)
        return self.data[start : self.data.index(b"\0", start)].decode()

    def exports(self):
        table = self.offset(self.number("<I", self.directories))
        count, names = self.number("<I", table + 24), self.offset(self.number("<I", table + 32))
        return {self.text(self.number("<I", names + 4 * i)) for i in range(count)}

    def imports(self):
        """The DLL and the function of each import, also of those that are loaded at the first use."""
        for directory, size, name_field, thunk_fields in ((1, 20, 12, (0, 16)), (13, 32, 4, (16,))):
            address = self.number("<I", self.directories + 8 * directory)
            entry = self.offset(address) if address else None
            while entry and self.number("<I", entry + name_field):
                dll = self.text(self.number("<I", entry + name_field)).lower()
                thunk = self.offset(next(filter(None, (self.number("<I", entry + field) for field in thunk_fields))))
                kind, width = ("<Q", 8) if self.is_64_bit else ("<I", 4)
                while value := self.number(kind, thunk):
                    is_ordinal = value >> (width * 8 - 1)
                    yield dll, f"#{value & 0xFFFF}" if is_ordinal else self.text((value & 0x7FFFFFFF) + 2)
                    thunk += width
                entry += size


def write_list(folders):
    lines = []
    x86, x64 = (
        {path.name.lower(): PortableExecutable(path).exports() for path in pathlib.Path(folder).glob("*.[dD][lL][lL]")}
        for folder in folders
    )
    for dll in sorted(x86.keys() & x64.keys()):
        for system, names in (
            ("both", x86[dll] & x64[dll]),
            ("x86", x86[dll] - x64[dll]),
            ("x64", x64[dll] - x86[dll]),
        ):
            lines.append(f"{dll} {system} {' '.join(sorted(names))}".rstrip() + "\n")
    LIST.write_text("".join(lines), encoding="ascii", newline="\n")


def read_list(system):
    functions = {}
    for line in LIST.read_text(encoding="ascii").splitlines():
        dll, line_system, *names = line.split()
        if line_system in ("both", system):
            functions.setdefault(dll, set()).update(names)
    return functions


def check(path):
    plugin = PortableExecutable(path)
    xp = read_list("x64" if plugin.is_64_bit else "x86")
    missing = []
    for dll, name in plugin.imports():
        # Ordinals are the same in all versions of Winsock, which is the only DLL that we use them with.
        if name not in xp.get(dll, ()) and not (dll == "ws2_32.dll" and name.startswith("#")):
            missing.append(f"{dll}: {name}")
    print(f"{path}: for Windows {plugin.windows}, {len(missing)} functions that XP lacks", *missing, sep="\n  ")
    return plugin.windows == ("5.02" if plugin.is_64_bit else "5.01") and not missing


def main(arguments):
    if arguments[:1] == ["--list"]:
        write_list(arguments[1:3])
        return 0
    results = [check(path) for path in arguments]
    return 0 if results and all(results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
