#!/usr/bin/env python3
import os
import sys
import json
import subprocess

def get_lsusb_dict():
    names = {}
    try:
        res = subprocess.run(["lsusb"], capture_output=True, text=True, check=True)
        for line in res.stdout.strip().splitlines():
            parts = line.split()
            if len(parts) >= 7 and parts[0] == "Bus" and parts[2] == "Device":
                bus = parts[1].lstrip("0") or "0"
                dev = parts[3].rstrip(":").lstrip("0") or "0"
                name = " ".join(parts[6:])
                names[(bus, dev)] = name
    except Exception:
        pass
    return names

def get_usb_devices():
    devices = []
    base = "/sys/bus/usb/devices"
    lsusb_names = get_lsusb_dict()

    if not os.path.exists(base):
        return []

    for name in os.listdir(base):
        if ":" in name:
            continue
        dev_path = os.path.join(base, name)
        vendor_file = os.path.join(dev_path, "idVendor")
        product_file = os.path.join(dev_path, "idProduct")
        if not (os.path.exists(vendor_file) and os.path.exists(product_file)):
            continue

        try:
            with open(vendor_file) as f: vid = f.read().strip()
            with open(product_file) as f: pid = f.read().strip()
        except Exception:
            continue

        def read_or_empty(fn):
            p = os.path.join(dev_path, fn)
            if os.path.exists(p):
                try:
                    with open(p, errors="replace") as f:
                        return f.read().strip()
                except Exception:
                    pass
            return ""

        manufacturer = read_or_empty("manufacturer")
        product = read_or_empty("product")
        serial = read_or_empty("serial")
        busnum = read_or_empty("busnum")
        devnum = read_or_empty("devnum")
        speed_raw = read_or_empty("speed")
        removable = read_or_empty("removable")

        bus_key = busnum.lstrip("0") or "0"
        dev_key = devnum.lstrip("0") or "0"
        lsusb_name = lsusb_names.get((bus_key, dev_key), "")

        if not product and lsusb_name:
            product = lsusb_name
        elif not product:
            product = f"USB Device ({vid}:{pid})"

        serial_ports = []
        block_devs = []

        for entry in os.listdir(dev_path):
            if entry.startswith(name + ":"):
                iface_path = os.path.join(dev_path, entry)
                for root_dir, dirs, _ in os.walk(iface_path):
                    if "tty" in dirs:
                        tdir = os.path.join(root_dir, "tty")
                        try:
                            for t in os.listdir(tdir):
                                serial_ports.append(f"/dev/{t}")
                        except Exception:
                            pass
                    for d in dirs:
                        if d.startswith("ttyUSB") or d.startswith("ttyACM"):
                            serial_ports.append(f"/dev/{d}")
                    if "block" in dirs:
                        bdir = os.path.join(root_dir, "block")
                        try:
                            for b in os.listdir(bdir):
                                block_devs.append(b)
                        except Exception:
                            pass

        serial_ports = sorted(list(set(serial_ports)))
        block_devs = sorted(list(set(block_devs)))

        mountpoints = []
        if block_devs:
            try:
                with open("/proc/mounts") as f:
                    for line in f:
                        parts = line.split()
                        if len(parts) >= 2:
                            for bd in block_devs:
                                if f"/dev/{bd}" in parts[0]:
                                    mountpoints.append({
                                        "device": parts[0],
                                        "mountpoint": parts[1]
                                    })
            except Exception:
                pass

        speed_text = ""
        if speed_raw:
            try:
                speed_int = int(speed_raw)
                if speed_int >= 1000:
                    speed_text = f"{speed_int / 1000:.1f} Gbps".replace(".0 ", " ")
                else:
                    speed_text = f"{speed_int} Mbps"
            except Exception:
                speed_text = f"{speed_raw} Mbps"

        is_root_hub = (vid == "1d6b")
        prod_low = (product + " " + manufacturer + " " + lsusb_name).lower()
        if is_root_hub:
            category = "hub"
            icon = "󰘦"
        elif serial_ports or "uart" in prod_low or "serial" in prod_low or "ftdi" in prod_low or "ch340" in prod_low or "cp210" in prod_low:
            category = "serial"
            icon = "󱤚"
        elif block_devs or "storage" in prod_low or "drive" in prod_low or "flash" in prod_low:
            category = "storage"
            icon = "󱪢"
        elif "mouse" in prod_low or "pointer" in prod_low:
            category = "mouse"
            icon = "󰍽"
        elif "keyboard" in prod_low:
            category = "keyboard"
            icon = "󰌌"
        elif "camera" in prod_low or "webcam" in prod_low:
            category = "camera"
            icon = "󰄀"
        elif "headset" in prod_low or "audio" in prod_low:
            category = "audio"
            icon = "󰋋"
        elif "bluetooth" in prod_low:
            category = "bluetooth"
            icon = "󰂯"
        elif "fingerprint" in prod_low:
            category = "fingerprint"
            icon = "󰈔"
        else:
            category = "device"
            icon = "󱊞"

        serial_port_str = ", ".join(serial_ports) if serial_ports else ""

        devices.append({
            "sys_name": name,
            "vid": vid,
            "pid": pid,
            "id": f"{vid}:{pid}",
            "manufacturer": manufacturer,
            "product": product,
            "serial": serial,
            "busnum": busnum,
            "devnum": devnum,
            "speed": speed_text,
            "is_root_hub": is_root_hub,
            "removable": removable,
            "serial_ports": serial_ports,
            "serial_port_str": serial_port_str,
            "block_devices": block_devs,
            "mountpoints": mountpoints,
            "category": category,
            "icon": icon
        })

    devices.sort(key=lambda d: (d["is_root_hub"], d["product"].lower()))
    return devices

def main():
    if len(sys.argv) > 1 and sys.argv[1] == "eject":
        if len(sys.argv) > 2:
            target = sys.argv[2]
            subprocess.run(["udisksctl", "unmount", "-b", target], capture_output=True)
            res = subprocess.run(["udisksctl", "power-off", "-b", target], capture_output=True, text=True)
            print(json.dumps({"success": res.returncode == 0, "message": res.stdout or res.stderr}))
            return
        print(json.dumps({"success": False, "message": "Missing device argument"}))
        return

    devs = get_usb_devices()
    data = json.dumps(devs)

    # Store cache OUTSIDE of ~/.config/omarchy/plugins/ so file watchers don't loop
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
    cache_path = os.path.join(runtime_dir, "omarchy-usb-devices.json")
    try:
        with open(cache_path + ".tmp", "w") as f:
            f.write(data)
        os.replace(cache_path + ".tmp", cache_path)
    except Exception:
        pass

    print(data)

if __name__ == "__main__":
    main()
