# QBi_app

Mac and iPhone app for the QBi robot: see its battery, send it looking for
people, or drive it while watching through its camera and talking through its
speaker. SwiftUI, one target for both, no dependencies.

The robot's side is `qbi_app_server` in
[QBi_Core](https://github.com/qdaurat/QBi_Core). The messages between them are
in its `qbi_app_server/PROTOCOL.md`; change both sides together.

## Run it

Open `QBi.xcodeproj`, pick **My Mac**, press Run. The app finds the robot on the
same Wi-Fi by itself; Settings takes an address when it does not.

For an iPhone, pick a team under the QBi target's Signing & Capabilities first.
With a free Apple ID the app has to be reinstalled every 7 days.

## Without a robot

In QBi_Core, once:

    python3 -m venv .venv
    .venv/bin/pip install "numpy<2" "opencv-python-headless<4.11" websockets

then

    .venv/bin/python -m qbi_app_server.qbi_app_server --sim

and set the app's address to `localhost`.

## Keys on the Mac

| | |
|---|---|
| W S, up down | walk |
| A D | sidestep |
| Z C, left right | turn |
| T / B | stand or sit / bark |
| V (hold) | talk |
| Space | **stop**: servo power off, the robot drops |

## Layout

    QBi/Robot        connection, discovery, camera stream, microphone
    QBi/Views        home, drive, find & follow, settings
    QBi/Components   render with live eyes, thumbsticks, buttons
    Config           Info.plist and sandbox entitlements
    QBiTests         unit tests, plus a live one (see LiveServerTests.swift)

`robot.png` has its two eye displays blanked: the app draws the eyes, at
positions measured on that picture (`RobotRender.swift`). A new render needs
the same treatment and new numbers.
