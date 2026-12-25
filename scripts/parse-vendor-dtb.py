#!/usr/bin/env python3
"""Dump flattened device tree nodes that match a compatible/name filter.

Used during the firmware stage to read the board's own hardware description out of the
stock firmware images (ColorOS C.14 dtbo/dtbo-table entries), so that every register
address and IRQ that ends up in dts/rmx1901.dts comes from the handset instead of a
guess. No external tool is required: this parses the FDT blob directly.

usage: parse-vendor-dtb.py BLOB [-m substr] [--all] [--props] [-o out.dts]
  -m substr   only print nodes whose full path or compatible contains substr
  --all       print every node
  --props     print all properties (default: a fixed set of hardware-relevant ones)
  -o FILE     write a DTS fragment instead of a report
"""
import struct
import sys

MAGIC = 0xD00DFEED
FDT_BEGIN_NODE, FDT_END_NODE, FDT_PROP, FDT_NOP, FDT_END = 1, 2, 3, 4, 9

INTERESTING = (
    "compatible", "reg", "reg-names", "interrupts", "interrupt-names", "interrupt-parent",
    "clocks", "clock-names", "resets", "reset-names", "power-domains", "iommus",
    "phandle", "status", "label", "qcom,*,", "vdd", "vcc", "vdda", "lanes-per-direction",
    "bus-width", "address-cells", "#address-cells", "#size-cells", "#interrupt-cells",
    "gpios", "reset-gpios", "qcom,msm-id", "qcom,board-id", "model", "panel-width-pixels",
    "panel-height-pixels", "qcom,mdss-dsi-panel-name", "qcom,mdss-dsi-panel-width",
    "qcom,mdss-dsi-panel-height", "qcom,mdss-dsi-panel-framerate",
    "qcom,mdss-pan-physical-width-dimension", "qcom,mdss-pan-physical-height-dimension",
    "qcom,dsi-ctrl-num", "qcom,dsi-phy-num", "qcom,dsi-select-clocks",
)


class Fdt:
    def __init__(self, blob):
        (self.magic, self.totalsize, off_struct, off_strings, off_rsv, self.version,
         self.last_comp, self.boot_cpuid, self.size_strings, self.size_struct) = struct.unpack(
            ">10I", blob[:40])
        if self.magic != MAGIC:
            raise ValueError("not an FDT blob (magic 0x%08x)" % self.magic)
        self.struct = blob[off_struct:off_struct + self.size_struct]
        self.strings = blob[off_strings:off_strings + self.size_strings]
        self.blob = blob

    def string(self, off):
        end = self.strings.find(b"\0", off)
        return self.strings[off:end].decode("utf-8", "replace")

    def walk(self):
        stack = []      # open nodes, outermost first
        node = None
        pos = 0
        while pos < len(self.struct):
            tag = struct.unpack(">I", self.struct[pos:pos + 4])[0]
            pos += 4
            if tag == FDT_BEGIN_NODE:
                end = self.struct.find(b"\0", pos)
                name = self.struct[pos:end].decode("utf-8", "replace")
                pos = (end + 4) & ~3
                if node is not None:
                    stack.append(node)
                node = {"name": name, "props": {}}
                node["path"] = "/" + "/".join([p["name"] for p in stack if p["name"]] +
                                              ([name] if name else []))
            elif tag == FDT_END_NODE:
                yield node
                node = stack.pop() if stack else None
            elif tag == FDT_PROP:
                length, nameoff = struct.unpack(">II", self.struct[pos:pos + 8])
                pos += 8
                data = self.struct[pos:pos + length]
                pos = (pos + length + 3) & ~3
                if node is not None:
                    node["props"][self.string(nameoff)] = data
            elif tag in (FDT_NOP,):
                continue
            elif tag == FDT_END:
                break


def fmt_value(name, data):
    if not data:
        return "<empty>"
    if name == "compatible" or name.endswith("-names") or name in (
            "status", "label", "model", "method", "bus-width"):
        parts = [p.decode("utf-8", "replace") for p in data.split(b"\0") if p]
        if parts and all(32 <= ord(c) < 127 for p in parts for c in p):
            return " ".join('"%s"' % p for p in parts)
    try:
        text = data.rstrip(b"\0").decode("utf-8")
        if text and all(32 <= ord(c) < 127 for c in text) and len(text) < 120:
            return '"%s"' % text
    except UnicodeDecodeError:
        pass
    if len(data) % 4 == 0:
        words = struct.unpack(">%dI" % (len(data) // 4), data)
        if len(words) == 1:
            return "0x%x" % words[0]
        return " ".join("0x%x" % w for w in words)
    return data.hex()


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    path = argv[1]
    match = None
    everything = False
    all_props = False
    out = None
    i = 2
    while i < len(argv):
        a = argv[i]
        if a == "-m":
            match = argv[i + 1]
            i += 2
        elif a == "--all":
            everything = True
            i += 1
        elif a == "--props":
            all_props = True
            i += 1
        elif a == "-o":
            out = argv[i + 1]
            i += 2
        else:
            print("unknown option", a)
            return 2
    with open(path, "rb") as fh:
        fdt = Fdt(fh.read())
    hits = []
    for node in fdt.walk():
        if node is None:
            continue
        comp = node["props"].get("compatible", b"").decode("utf-8", "replace")
        hay = node["path"] + " " + comp
        if everything or (match and match in hay):
            hits.append(node)
    lines = []
    for node in hits:
        lines.append(node["path"])
        for name, data in sorted(node["props"].items()):
            if all_props or any(k.rstrip("*") in name for k in INTERESTING):
                lines.append("  %-28s %s" % (name, fmt_value(name, data)))
        lines.append("")
    report = "matched nodes: %d\n\n%s" % (len(hits), "\n".join(lines))
    if out:
        with open(out, "w", encoding="utf-8") as fh:
            fh.write(report)
        print("matched nodes: %d -> %s" % (len(hits), out))
    else:
        print(report)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))