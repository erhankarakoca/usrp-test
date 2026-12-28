"""A stand-in for the network port of a USRP-2955.

It shows how the real USRP driver judges the version of an FPGA image, and whether
anything tries to load another image onto the radio. It answers register reads and
writes like the radio's firmware (UHD source: x300_fw_common.h, x300_main.c,
x300_mb_eeprom.cpp). It has no radio part, so nothing can be received with it.

usage: standin2955.py ADDRESS VERSIONFILE LOGFILE
VERSIONFILE holds the image version, for example 39.2, and maybe the word busy: then
another program seems to be using the radio. It may change at any time.
"""
import select, socket, struct, sys, time

SHARED, REGISTERS = 0x6000, 0xA000                      # memory of the firmware, registers of the FPGA
STATUS, TIME, SOURCE = SHARED + 20, SHARED + 24, SHARED + 28    # which program is using the radio
ACK, POKE, PEEK = 1, 4, 8
COMMANDS, DATA, IMAGE, FRAMESIZE, READBACK = 49152, 49153, 49157, 49158, 49159      # UDP ports


def identity(serial, address):
    ip = socket.inet_aton(address)
    e = struct.pack('<HHH2x', 11, 30960, 7)             # revision, product 30960 is the 2955, compatible revision
    e += bytes.fromhex('00802f000001') + b'\0\0' + bytes.fromhex('00802f000002') + b'\0\0'
    e += ip[:3] + b'\1' + socket.inet_aton('255.255.255.0') * 4 + ip * 4 + b'\0' * 16
    return e + b'stand-in'.ljust(23, b'\0') + serial.encode().ljust(9, b'\0')


def main(address, version_file, log_file):
    log = open(log_file, 'a', buffering=1)
    memory = {SHARED: 6 << 16 | 1, SHARED + 4: 0x1234ABCD, SHARED + 40: 64,       # firmware 6.1, no GPS receiver
              REGISTERS + 4 * 3: 0x67, REGISTERS + 4 * 4: 0, REGISTERS + 4 * 5: 1}
    data = identity('31ABC55', address)
    for k in range(0, len(data) - 3, 4):
        memory[SHARED + 4 * 13 + k] = struct.unpack('>I', data[k:k + 4])[0]
    sockets = {}
    for port in (COMMANDS, DATA, IMAGE, READBACK, FRAMESIZE):
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind((address, port)); sockets[s] = port
    print('stand-in ready at', address, file=log)
    claimed, asked, links, callers = 0.0, set(), 0, set()
    while True:
        for s in select.select(list(sockets), [], [], 0.25)[0]:
            try:
                packet, sender = s.recvfrom(65535)
            except ConnectionResetError:                # Windows reports a caller that has gone away
                continue
            if sender not in callers:
                callers.add(sender); print('somebody new talks to the radio, port', sockets[s], file=log)
            if sockets[s] == DATA:                      # the driver accepted the radio and asks for its receiver parts
                links += 1
                if links in (1, 10, 100, 1000): print('data link used, packet %d: %s' % (links, packet[:24].hex()), file=log)
            elif sockets[s] == READBACK:
                print('somebody reads the image back', packet[:16].hex(), file=log)
            elif sockets[s] == IMAGE:
                print('SOMEBODY TRIES TO LOAD AN IMAGE', packet[:16].hex(), file=log)
            elif sockets[s] == FRAMESIZE and len(packet) >= 8:
                wanted = struct.unpack('>II', packet[:8])[1]
                s.sendto(struct.pack('>II', 2, len(packet)).ljust(min(wanted, 9000), b'\0'), sender)
            elif sockets[s] == COMMANDS and len(packet) >= 16:
                if memory.get(STATUS) and time.time() - claimed > 2:
                    memory[STATUS] = memory[TIME] = memory[SOURCE] = 0
                version, *state = open(version_file).read().split()
                if state:
                    memory[STATUS], memory[SOURCE], claimed = 1, 0x0BADCAFE, time.time()
                flags, number, place, value = struct.unpack('>IIII', packet[:16])
                if flags & PEEK:
                    value = memory.get(place, 0)
                    if place == REGISTERS + 4 * 6:      # the version of the FPGA image
                        major, minor = version.split('.')
                        value = int(major) << 16 | int(minor)
                        if (sender, value) not in asked:
                            asked.add((sender, value)); print('image version asked, answered %s.%s' % (major, minor), file=log)
                    elif place == REGISTERS + 4 * 10:   # the build of the image: UHD 4.6 or 4.9
                        value = {'39.2': 0x06A990D9, '39.3': 0x0CCF87EB}.get(version, 0x01234567)
                        print('image build asked', file=log)
                if flags & POKE and not state:
                    if place == TIME:
                        if value and value != memory.get(TIME):
                            memory[STATUS] = 1; claimed = time.time()
                        elif not value:
                            memory[STATUS] = memory[SOURCE] = 0
                    if SHARED <= place < SHARED + 0x2000:   # a register is not a memory: commands do not stay in it
                        memory[place] = value
                if flags & ACK:
                    s.sendto(struct.pack('>IIII', flags, number, place, value), sender)


if __name__ == '__main__':
    main(*sys.argv[1:4])
