"""A stand-in for the desktop's secret service, as far as libsecret's calls need it, for the keychain's tests.

    service.py open     items kept in memory
    service.py locked   the one item locked, and every prompt dismissed

Only ever run on a test's own bus (tools/with_private_bus.sh). Prints "ready" once it owns the name.
"""

import os
import sys

from gi.repository import Gio, GLib

ROOT = "/org/freedesktop/secrets"
COLLECTION = ROOT + "/collection/test"
ALIAS = ROOT + "/aliases/default"
SESSION = ROOT + "/session/s1"
PROMPT = ROOT + "/prompt/p1"
PREFIX = "org.freedesktop.Secret."

INTERFACES = """<node>
 <interface name="org.freedesktop.Secret.Service">
  <method name="OpenSession"><arg type="s" direction="in"/><arg type="v" direction="in"/>
   <arg type="v" direction="out"/><arg type="o" direction="out"/></method>
  <method name="SearchItems"><arg type="a{ss}" direction="in"/><arg type="ao" direction="out"/>
   <arg type="ao" direction="out"/></method>
  <method name="Unlock"><arg type="ao" direction="in"/><arg type="ao" direction="out"/>
   <arg type="o" direction="out"/></method>
  <method name="GetSecrets"><arg type="ao" direction="in"/><arg type="o" direction="in"/>
   <arg type="a{o(oayays)}" direction="out"/></method>
  <method name="ReadAlias"><arg type="s" direction="in"/><arg type="o" direction="out"/></method>
  <property name="Collections" type="ao" access="read"/>
 </interface>
 <interface name="org.freedesktop.Secret.Collection">
  <method name="CreateItem"><arg type="a{sv}" direction="in"/><arg type="(oayays)" direction="in"/>
   <arg type="b" direction="in"/><arg type="o" direction="out"/><arg type="o" direction="out"/></method>
  <method name="SearchItems"><arg type="a{ss}" direction="in"/><arg type="ao" direction="out"/></method>
  <property name="Items" type="ao" access="read"/><property name="Label" type="s" access="read"/>
  <property name="Locked" type="b" access="read"/><property name="Created" type="t" access="read"/>
  <property name="Modified" type="t" access="read"/>
 </interface>
 <interface name="org.freedesktop.Secret.Item">
  <method name="Delete"><arg type="o" direction="out"/></method>
  <method name="GetSecret"><arg type="o" direction="in"/><arg type="(oayays)" direction="out"/></method>
  <property name="Locked" type="b" access="read"/><property name="Attributes" type="a{ss}" access="read"/>
  <property name="Label" type="s" access="read"/><property name="Created" type="t" access="read"/>
  <property name="Modified" type="t" access="read"/>
 </interface>
 <interface name="org.freedesktop.Secret.Prompt">
  <method name="Prompt"><arg type="s" direction="in"/></method>
  <method name="Dismiss"/>
  <signal name="Completed"><arg type="b"/><arg type="v"/></signal>
 </interface>
</node>"""


class Service:
    def __init__(self, bus, locked):
        self.bus = bus
        self.locked = locked
        # path: (attributes, label, value, content type, registration)
        self.items = {}
        self.made = 0
        self.node = Gio.DBusNodeInfo.new_for_xml(INTERFACES)
        self.register(ROOT, "Service")
        self.register(COLLECTION, "Collection")
        self.register(ALIAS, "Collection")
        self.register(PROMPT, "Prompt")
        if locked:
            self.add(
                {"service": "tests", "account": "one"}, "locked", b"x", "text/plain"
            )

    def register(self, path, interface):
        return self.bus.register_object(
            path,
            self.node.lookup_interface(PREFIX + interface),
            self.call,
            self.get,
            None,
        )

    def add(self, attributes, label, value, kind):
        self.made += 1
        path = f"{COLLECTION}/{self.made}"
        self.items[path] = [attributes, label, value, kind, self.register(path, "Item")]
        return path

    def found(self, wanted):
        # (the schema's name is among what is asked for)
        return [
            p for p, item in self.items.items() if wanted.items() <= item[0].items()
        ]

    def secret(self, path):
        _, _, value, kind, _ = self.items[path]
        return (SESSION, b"", value, kind)

    def get(self, _bus, _sender, path, _interface, name):
        if name == "Collections":
            return GLib.Variant("ao", [COLLECTION])
        if name == "Items":
            return GLib.Variant("ao", list(self.items))
        if name == "Locked":
            return GLib.Variant("b", self.locked)
        if name == "Attributes":
            return GLib.Variant("a{ss}", self.items[path][0])
        if name == "Label":
            return GLib.Variant(
                "s", self.items[path][1] if path in self.items else "Test"
            )
        return GLib.Variant("t", 0)

    def call(self, _bus, _sender, path, _interface, method, parameters, invocation):
        answer = getattr(self, "do_" + method)(
            path, *parameters.unpack(), invocation=invocation
        )
        if answer is not None:
            invocation.return_value(answer)

    def do_OpenSession(self, _path, algorithm, _input, invocation):
        if algorithm != "plain":
            invocation.return_dbus_error(
                "org.freedesktop.DBus.Error.NotSupported", "plain only"
            )
            return None
        return GLib.Variant("(vo)", (GLib.Variant("s", ""), SESSION))

    def do_SearchItems(self, path, wanted, invocation):
        found = self.found(wanted)
        if path != ROOT:
            return GLib.Variant("(ao)", (found,))
        return GLib.Variant("(aoao)", ([], found) if self.locked else (found, []))

    def do_Unlock(self, _path, objects, invocation):
        if self.locked:
            return GLib.Variant("(aoo)", ([], PROMPT))
        return GLib.Variant("(aoo)", (objects, "/"))

    def do_GetSecrets(self, _path, objects, _session, invocation):
        return GLib.Variant(
            "(a{o(oayays)})", ({p: self.secret(p) for p in objects if p in self.items},)
        )

    def do_ReadAlias(self, _path, name, invocation):
        return GLib.Variant("(o)", (COLLECTION if name == "default" else "/",))

    def do_CreateItem(self, _path, properties, secret, replace, invocation):
        if self.locked:
            return GLib.Variant("(oo)", ("/", PROMPT))
        attributes = properties[PREFIX + "Item.Attributes"]
        label = properties[PREFIX + "Item.Label"]
        value, kind = bytes(secret[2]), secret[3]
        same = [p for p, item in self.items.items() if item[0] == attributes]
        if replace and same:
            self.items[same[0]][1:4] = [label, value, kind]
            return GLib.Variant("(oo)", (same[0], "/"))
        return GLib.Variant("(oo)", (self.add(attributes, label, value, kind), "/"))

    def do_Delete(self, path, invocation):
        if self.locked:
            return GLib.Variant("(o)", (PROMPT,))
        self.bus.unregister_object(self.items.pop(path)[4])
        return GLib.Variant("(o)", ("/",))

    def do_GetSecret(self, path, _session, invocation):
        return GLib.Variant("((oayays))", (self.secret(path),))

    def do_Prompt(self, path, _window, invocation):
        invocation.return_value(None)
        dismissed = GLib.Variant("(bv)", (True, GLib.Variant("s", "")))
        self.bus.emit_signal(None, path, PREFIX + "Prompt", "Completed", dismissed)

    def do_Dismiss(self, _path, invocation):
        return GLib.Variant("()", ())


def main():
    if os.environ.get("OOIDGET_PRIVATE_BUS") != "1":
        sys.exit("service.py: only on a test's own bus (tools/with_private_bus.sh)")
    mode = sys.argv[1] if len(sys.argv) == 2 else ""
    if mode not in ("open", "locked"):
        sys.exit("service.py: open or locked")
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    Service(bus, mode == "locked")
    loop = GLib.MainLoop()

    def owned(*_):
        print("ready", flush=True)

    Gio.bus_own_name_on_connection(
        bus, "org.freedesktop.secrets", Gio.BusNameOwnerFlags.NONE, owned, None
    )
    # (a test that died leaves nothing running)
    GLib.timeout_add_seconds(60, loop.quit)
    loop.run()


main()
