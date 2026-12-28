function [info, status] = probesdru(which)
%PROBESDRU Virtual stand-in: the text a real radio prints about itself.
b = VirtualBench.current; k = b.lookUp(which, which); status = 0;
head = sprintf('[INFO] [UHD] Virtual radios; UHD_%s\n', getSDRuDriverVersion);
if isempty(k), info = [head 'Error: LookupError: KeyError: No devices found']; status = 1; return; end
r = b.Radios(k); if strcmp(r.Platform,'X310'), countProbe(b); end
if any(b.Probed == r.ProbeFailsAt), info = [head 'Error: RfnocError: Timed out getting recv buff for management transaction']; status = 1; return; end
if strcmp(r.Image, 'lost'), info = [head 'Error: RuntimeError: x300 fw communication failure']; status = 1; return; end
switch r.Status
    case 'Not compatible'
        info = [head sprintf('Error: RuntimeError: Expected FPGA compatibility number 39.0, but got 36.0:\nThe FPGA image on your device is not compatible with this host code build.')]; status = 1; return
    case 'Busy'
        info = [head 'Error: RuntimeError: Someone else has claimed this device.']; status = 1; return
end
if strcmp(r.Platform,'B210')
    info = [head sprintf(['[INFO] [B200] Detected Device: B210\n[INFO] [B200] Operating over USB %d.\n[INFO] [B200] Initialize CODEC control...\n' ...
        '|       Device: B-Series Device\n|   |       Mboard: B210\n|   |   serial: %s\n|   |   FW Version: 8.0\n|   |   FPGA Version: 16.0\n'], r.Usb, r.Serial)];
else
    card = sprintf('|   |     RX Dboard: %%s\n|   |   |       ID: TwinRX Rev C (0x0095)\n|   |   |   |       Name: TwinRX RX0\n|   |   |   |       Antennas: RX1, RX2\n');
    info = [head sprintf(['[INFO] [X300] X300 initialization sequence...\n|       Device: X-Series Device\n|   |       Mboard: X310\n|   |   revision: 11\n' ...
        '|   |   product: 30960\n|   |   ip-addr0: %s\n|   |   serial: %s\n|   |   FW Version: 6.1\n|   |   FPGA Version: %s\n|   |   FPGA git hash: %s\n' ...
        '|   |   Time sources:  internal, external, gpsdo\n'], r.Address, r.Serial, r.Image, r.Build) sprintf(card,'0/Radio#0')];
    if r.Cards > 1, info = [info sprintf(card,'0/Radio#1')]; end
end
end
