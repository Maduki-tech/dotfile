#!/usr/bin/env python3
"""Minimal BlueZ Agent1 for standalone Hyprland + Quickshell sessions.

Registers a default NoInputNoOutput pairing agent on the system D-Bus so
outgoing pairings initiated from the Quickshell Bluetooth drawer (such as
mice, keyboards, and headphones) succeed and mark the device as trusted.
"""

import signal
import sys
import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

BUS_NAME = "org.bluez"
AGENT_IFACE = "org.bluez.Agent1"
AGENT_MANAGER_IFACE = "org.bluez.AgentManager1"
DEVICE_IFACE = "org.bluez.Device1"
PROPS_IFACE = "org.freedesktop.DBus.Properties"
AGENT_PATH = "/org/bluez/quickshell_agent"
CAPABILITY = "NoInputNoOutput"


def trust_device(bus, device_path):
    try:
        obj = bus.get_object(BUS_NAME, device_path)
        props = dbus.Interface(obj, PROPS_IFACE)
        props.Set(DEVICE_IFACE, "Trusted", dbus.Boolean(True))
    except dbus.DBusException as err:
        print(f"bluetooth-agent: failed to trust {device_path}: {err}", file=sys.stderr, flush=True)


class Agent(dbus.service.Object):
    def __init__(self, bus, path):
        super().__init__(bus, path)
        self._bus = bus

    @dbus.service.method(AGENT_IFACE, in_signature="", out_signature="")
    def Release(self):
        print("bluetooth-agent: released", flush=True)

    @dbus.service.method(AGENT_IFACE, in_signature="os", out_signature="")
    def AuthorizeService(self, device, uuid):
        print(f"bluetooth-agent: authorize service {uuid} for {device}", flush=True)
        trust_device(self._bus, device)

    @dbus.service.method(AGENT_IFACE, in_signature="o", out_signature="s")
    def RequestPinCode(self, device):
        print(f"bluetooth-agent: pin code for {device}", flush=True)
        trust_device(self._bus, device)
        return "0000"

    @dbus.service.method(AGENT_IFACE, in_signature="o", out_signature="u")
    def RequestPasskey(self, device):
        print(f"bluetooth-agent: passkey for {device}", flush=True)
        trust_device(self._bus, device)
        return dbus.UInt32(0)

    @dbus.service.method(AGENT_IFACE, in_signature="ouq", out_signature="")
    def DisplayPasskey(self, device, passkey, entered):
        print(f"bluetooth-agent: display passkey {passkey:06d} for {device}", flush=True)

    @dbus.service.method(AGENT_IFACE, in_signature="os", out_signature="")
    def DisplayPinCode(self, device, pincode):
        print(f"bluetooth-agent: display pincode {pincode} for {device}", flush=True)

    @dbus.service.method(AGENT_IFACE, in_signature="ou", out_signature="")
    def RequestConfirmation(self, device, passkey):
        print(f"bluetooth-agent: confirm passkey {passkey:06d} for {device}", flush=True)
        trust_device(self._bus, device)

    @dbus.service.method(AGENT_IFACE, in_signature="o", out_signature="")
    def RequestAuthorization(self, device):
        print(f"bluetooth-agent: authorize {device}", flush=True)
        trust_device(self._bus, device)

    @dbus.service.method(AGENT_IFACE, in_signature="", out_signature="")
    def Cancel(self):
        print("bluetooth-agent: cancelled", flush=True)


def register_agent(bus):
    try:
        obj = bus.get_object(BUS_NAME, "/org/bluez")
        manager = dbus.Interface(obj, AGENT_MANAGER_IFACE)
        try:
            manager.RegisterAgent(AGENT_PATH, CAPABILITY)
        except dbus.DBusException as err:
            if err.get_dbus_name() != "org.bluez.Error.AlreadyExists":
                raise
        manager.RequestDefaultAgent(AGENT_PATH)
        print(f"bluetooth-agent: registered ({CAPABILITY})", flush=True)
    except dbus.DBusException as err:
        print(f"bluetooth-agent: registration deferred: {err}", file=sys.stderr, flush=True)


def main():
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    Agent(bus, AGENT_PATH)
    register_agent(bus)

    def on_name_owner_changed(name, old_owner, new_owner):
        if name == BUS_NAME and new_owner:
            register_agent(bus)

    bus.add_signal_receiver(
        on_name_owner_changed,
        dbus_interface="org.freedesktop.DBus",
        signal_name="NameOwnerChanged",
        arg0=BUS_NAME,
    )

    loop = GLib.MainLoop()

    def handle_stop(*_args):
        loop.quit()

    signal.signal(signal.SIGTERM, handle_stop)
    signal.signal(signal.SIGINT, handle_stop)
    loop.run()


if __name__ == "__main__":
    main()
