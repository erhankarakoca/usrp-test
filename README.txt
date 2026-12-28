USRP TEST for USRP B210 and USRP-2955
=====================================

Copy the ZIP to the PC and extract it. (If Windows blocks the files, right-click
the ZIP before extracting, choose Properties and tick Unblock.) Then
double-click RUN_USRP_TEST.bat.

A window opens. It shows every connected radio with its serial number and fills
in the results: receiving, transmitting, signal strength, direction finding and
bandwidth. The black window behind it does the work, so keep that one open.


WHAT YOU CAN CONNECT
--------------------
- One B210, or several at once
- One USRP-2955 alone
- One USRP-2955 together with one, two or more B210s

Only ONE 2955 at a time. All 2955s keep the address 192.168.10.2, and two radios
with the same address cannot be told apart.

To test several 2955s: wait until the window says "Ready for the next radio",
then move the network cable to the next 2955. Its test starts by itself after
about a minute. If nothing happens within 2 minutes, restart the network card
(see "If something goes wrong"). Leave the cable where it is while a test is
running. The same works for a B210 that you plug in later. All radios of one run
end up in one report. Close the black window when you are done.

Close it also before you use the radios in another program. If you open another
MATLAB window while the test waits for the next radio, the test ends by itself,
so that it does not get in the way.

To test a radio again that did not pass or that got a warning, unplug it. Wait
until the window says "not connected now", then connect it again.


BEFORE THE FIRST RUN (Windows)
------------------------------
1. MATLAB R2026a with two add-ons (Home > Add-Ons). Each radio needs its own:
     B210       Communications Toolbox Support Package for USRP Radio
     USRP-2955  Wireless Testbench Support Package for NI USRP Radios
   They need the Communications, DSP System and Signal Processing Toolboxes,
   and the one for the 2955 also needs Wireless Testbench.
   The setup of the B210 add-on installs the USB driver, so run it once.
   When the 2955 add-on offers to set up the radio, close that window if your
   2955s already work with MATLAB. The next section explains why.
2. Give the network adapter that goes to the 2955 the fixed address
   192.168.10.1, mask 255.255.255.0. The 2955 itself stays at 192.168.10.2.
   Leave all other settings of the adapter as Windows sets them.
3. Connect a B210 straight to a USB 3 port, without a hub. If it came with a
   power supply, plug that in as well.
4. Put an antenna on every port.
     B210       4 ports: TX/RX and RX2, on side A and side B (2.4 GHz)
     USRP-2955  all 4 receive inputs
   A port without an antenna looks like a broken channel. If side B of your
   B210s has no antennas, set channelsB210 to 1 in usrp_test_settings.m.
   Place the radios 0.5 to 5 metres apart.
   Do not connect a transmitter to a receiver with a bare cable.
   If an RF switch sits in front of the 2955, set it to the antennas, and give
   the B210 a transmit antenna. In the calibration position the signal comes
   through a cable: the test then says nothing about the antennas.
5. Set sleep to "Never" while you test (Windows Settings > System > Power).
   Otherwise the computer may go to sleep in the middle of a test.


THE FPGA IMAGE OF A 2955: USE R2026a
------------------------------------
Test 2955s with MATLAB R2026a only. A 2955 keeps its FPGA image when it is
switched off. If the image is not the one that a MATLAB release expects, MATLAB
replaces it as soon as it opens the radio. If that is interrupted, the radio may
not answer any more.

So this test first reads every 2955 with the driver's own programs, which change
nothing. It opens the radio in MATLAB only if
- MATLAB is R2026a, and
- the image is the one that comes with R2026a: version 39.2, build 6a990d9.
Otherwise it says why and leaves the radio alone. It never loads an image. After
the test it reads the image again and tells you if it has changed.

If a 2955 has another image:
1. Do not open that radio in MATLAB, not even to look at it.
2. Check it a second time with your lab's own radio check. If that one finds
   39.2, do NOT write anything: this test has misread the radio, and the
   _log.txt file in the "results" folder shows what it has read.
3. Does somebody still need the image that is on it? Ask first.
4. Have the R2026a image (39.2) written to it with the tool that your lab uses
   for this. NEVER switch the radio off or unplug it while it is being written.
5. Switch the radio off, wait 10 seconds, switch it on and wait 1 minute. Then
   run this test again.

With R2026b the test works for B210s, but it does not open a 2955. If both
releases are installed, it uses R2026a. To test only B210s with R2026b, press Y
within 10 seconds after the start. Testing a B210 takes one to three minutes
longer with R2026a, because its driver needs pauses. A B210 gets its firmware
from the PC every time, so there is nothing to do.


THE FIRST RUN, STEP BY STEP
---------------------------
1. RUN_VIRTUAL_TEST.bat, with no radio connected. It proves that MATLAB starts
   and the test runs on this PC.
2. RUN_USRP_TEST.bat with one B210 and one 2955.
3. Then the other radios.


WHAT THE TEST DOES
------------------
A run takes roughly 5 minutes, more with several radios. MATLAB needs up to a
minute to start, and connecting to a 2955 takes about 20 seconds each time.

- The B210s send a weak test signal between 2.40 and 2.48 GHz, at far below
  a milliwatt. Make sure you may transmit there where you are.
- The USRP-2955 can only receive. With a B210 connected it is tested with the
  B210's signal, which is the best test.
- A radio without a partner is checked with public signals from the air: FM
  radio and mobile networks. In a basement or a shielded room these may be
  missing. Then connect a B210 and a second radio.
- The transmit antennas of a B210 can only be proven by a second radio.
- Direction finding: the 2955 receives on all four inputs at 1 MS/s, set up like
  the direction finding example of MathWorks. No data may get lost. With a B210
  connected, the phase between the inputs must hold still as well. The test does
  not measure an angle.
- A 2955 is also tried at higher sample rates. That is only a measurement: a
  slow network connection is no fault as long as direction finding works.


RESULTS
-------
The button "Open the report" shows the report. Every run adds these files to
the "results" folder:
  USRP_report_<date>.html      the report, to read, print or send
  USRP_report_<date>.csv       all results as a table
  USRP_report_<date>_log.txt   details for finding a fault


TRY IT WITHOUT RADIOS
---------------------
RUN_VIRTUAL_TEST.bat (Windows) and RUN_VIRTUAL_TEST_MAC.command (Mac) run the
same test on simulated radios: a B210 and a 2955, and then a second 2955 as if
you had moved the cable. Those reports are marked VIRTUAL, their serial numbers
start with SIM, and they say nothing about real radios.


IF SOMETHING GOES WRONG
-----------------------
The window and the report say what to check. The most common problems:
- 2955 not found after it was switched on or after the cable was moved: wait 1
  minute. If it still does not appear, restart the network card: Control Panel >
  Network Connections > right-click it > Disable, then Enable.
- 2955 not found at all: check that the adapter has the address 192.168.10.1.
  Close other MATLAB windows, GNU Radio and LabVIEW: MATLAB does not see a
  radio that another program is using. Switch off any VPN and allow MATLAB in
  the Windows firewall.
- A channel is much weaker than the others: antenna, cable or connector.
- "The radio was not opened": see "THE FPGA IMAGE OF A 2955" above.
- B210 not found: close other programs that use it, unplug it and use another
  USB 3 port.
- Everything stands still: somebody may have clicked into the black window.
  Press Esc there.
- If a radio is told to stop sending and does not, the test ends and asks you
  to unplug it.
For anything else, the _log.txt file holds the full error messages.

Settings such as frequency, power limit, how long to wait for the next radio
and how many radios you want to test are in usrp_test_settings.m.
