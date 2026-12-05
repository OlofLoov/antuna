"""Copies an MPEG-TS file with the packets of one PID moved later in the
bytes, as broadcast muxers send sound after the pictures it plays with.

Usage: delay-ts-pid.py <in.ts> <out.ts> <pid> <packets>

Each packet of <pid> (hex, such as 0x101) goes out after the packet that
was <packets> places after it. The times inside the packets stay as they
are, and the packets of each PID keep their order.
"""

import sys

PACKET = 188


def main():
    source, target, pid, delay = sys.argv[1], sys.argv[2], int(sys.argv[3], 16), int(sys.argv[4])
    with open(source, "rb") as handle:
        data = handle.read()
    moved = []
    out = bytearray()
    for number, offset in enumerate(range(0, len(data) - PACKET + 1, PACKET)):
        packet = data[offset : offset + PACKET]
        while moved and moved[0][0] <= number:
            out += moved.pop(0)[1]
        if ((packet[1] & 0x1F) << 8) | packet[2] == pid:
            moved.append((number + delay, packet))
        else:
            out += packet
    for _, packet in moved:
        out += packet
    with open(target, "wb") as handle:
        handle.write(out)


main()
