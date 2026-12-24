USRP TEST for USRP B210 and USRP-2955
=====================================

Copy the ZIP to the PC and extract it. (If Windows blocks the files, right-click
the ZIP before extracting, choose Properties and tick Unblock.) Then
double-click RUN_USRP_TEST.bat.

A window opens. It shows every connected radio with its serial number and fills
in the results: receiving, transmitting, signal strength and bandwidth. The
black window behind it does the work, so keep that one open.


WHAT YOU CAN CONNECT
--------------------
- One B210, or several at once
- One USRP-2955 alone
- One USRP-2955 together with one or more B210s

Only ONE 2955 at a time. All 2955s keep the address 192.168.10.2, and two radios
with the same address cannot be told apart.

To test several 2955s: wait until the window says "Ready for the next radio",
then move the network cable to the next 2955. Its test starts by itself. The
same works for a B210 that you plug in later. All radios of one run end up in
one report. Close the black window when you are done.

To test a radio again that did not pass or that got a warning, unplug it. Wait
until the window says "not connected now", then connect it again.


BEFORE THE FIRST RUN (Windows)
------------------------------
1. MATLAB R2026a or R2026b with two add-ons (Home > Add-Ons). Each radio
   needs its own:
     B210       Communications Toolbox Support Package for USRP Radio
     USRP-2955  Wireless Testbench Support Package for NI USRP Radios
   They need the Communications, DSP System and Signal Processing Toolboxes,
   and the one for the 2955 also needs Wireless Testbench. Install them in
   every MATLAB release that you want to use.
   The setup of the B210 add-on installs the USB driver, so run it once.
   When the 2955 add-on offers to set up the radio, close that window if your
   2955s already work with MATLAB. The next section explains why.
2. Give the network adapter that goes to the 2955 the fixed address
   192.168.10.1, mask 255.255.255.0. The 2955 itself stays at 192.168.10.2.
3. Connect a B210 straight to a USB 3 port, without a hub.
4. Put an antenna on every port.
     B210       4 ports: TX/RX and RX2, on side A and side B (2.4 GHz)
     USRP-2955  all 4 receive inputs
   Place the radios 0.5 to 5 metres apart.
   Do not connect a transmitter to a receiver with a bare cable.
5. Set sleep to "Never" while you test (Windows Settings > System > Power).
   Otherwise the computer may go to sleep in the middle of a test.


R2026a OR R2026b?
-----------------
The test runs with either. If both are installed, it uses R2026a. To use
R2026b, press Y within 10 seconds after the start. Testing a B210 takes one to
three minutes longer with R2026a, because its driver needs pauses.

A 2955 keeps its FPGA image when it is switched off, and the image has to fit
the USRP driver (UHD) of MATLAB: UHD 4.6 in R2026a, UHD 4.9 in R2026b. Both
drivers need an image of version 39, whatever comes after the dot. R2026a
brings 39.2 and R2026b brings 39.3. So a 2955 that works with R2026a should
work with R2026b as it is.

This test never loads an image. It reads the version before and after the test
of every 2955. The report shows it, for example "FPGA image 39.2 is unchanged
after the test". If MATLAB itself changed the image, the test says so and stops.
MathWorks documents one case where MATLAB does that: when a 2955 still carries
the image of another Wireless Testbench application, such as basebandReceiver.
Never unplug a radio while an image is being loaded.

To be careful, test your first 2955 with R2026a, and try R2026b with only one
2955 before you connect the others.

If the test says that an image does not fit, that 2955 has no image of version
39 yet. Changing the MATLAB release does not help then. Prepare it once: type
radioSetupWizard in MATLAB R2026a and follow it. Do not do this to radios that
already work. If the radio was only used with LabVIEW, it may have to be
converted first, so that it answers like an Ettus X310. MathWorks refers to
this guide: https://kb.ettus.com/Running_UHD_and_GNU_Radio_on_NI_USRP-RIO

A B210 gets its firmware from the PC every time. There is nothing to do.


THE FIRST RUN, STEP BY STEP
---------------------------
1. RUN_VIRTUAL_TEST.bat, with no radio connected. It proves that MATLAB starts
   and the test runs on this PC.
2. RUN_USRP_TEST.bat with one B210 and one 2955.
3. Then the other radios.


WHAT THE TEST DOES
------------------
- The B210s send a weak test signal between 2.40 and 2.48 GHz, at far below
  a milliwatt. Make sure you may transmit there where you are.
- The USRP-2955 can only receive. With a B210 connected it is tested with the
  B210's signal, which is the best test.
- A radio without a partner is checked with public signals from the air: FM
  radio and mobile networks. In a basement or a shielded room these may be
  missing. Then connect a B210 and a second radio.
- The transmit antennas of a B210 can only be proven by a second radio.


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
- 2955 not found: check that the network adapter has the address 192.168.10.1.
  Close other MATLAB windows, GNU Radio and LabVIEW: MATLAB does not see a
  radio that another program is using. Switch off any VPN and allow MATLAB in
  the Windows firewall.
- A channel is much weaker than the others: antenna, cable or connector.
- 2955 "image does not fit": see "R2026a OR R2026b?" above.
- B210 not found: close other programs that use it, unplug it and use another
  USB 3 port.
- Everything stands still: somebody may have clicked into the black window.
  Press Esc there.
- If a radio is told to stop sending and does not, the test ends and asks you
  to unplug it.
For anything else, the _log.txt file holds the full error messages.

Settings such as frequency, power limit, how long to wait for the next radio
and how many radios you want to test are in usrp_test_settings.m.
