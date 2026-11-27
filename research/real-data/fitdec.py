"""Minimal FIT decoder (stdlib only) with developer-field support.
Returns a list of messages: dict(name, global_num, fields={name_or_num: value}, dev={name: value}).
Enough for ACTIVITY files written by Connect IQ apps (record/session/lap/event + developer fields)."""
import struct

BASE = {  # base type number -> (struct fmt, size, invalid)
    0: ("B", 1, 0xFF), 1: ("b", 1, 0x7F), 2: ("B", 1, 0xFF), 3: ("h", 2, 0x7FFF), 4: ("H", 2, 0xFFFF),
    5: ("i", 4, 0x7FFFFFFF), 6: ("I", 4, 0xFFFFFFFF), 7: ("s", 1, 0), 8: ("f", 4, None), 9: ("d", 8, None),
    10: ("B", 1, 0), 11: ("H", 2, 0), 12: ("I", 4, 0), 13: ("B", 1, 0xFF), 14: ("q", 8, 0x7FFFFFFFFFFFFFFF),
    15: ("Q", 8, 0xFFFFFFFFFFFFFFFF), 16: ("Q", 8, 0),
}
GLOBAL = {0: "file_id", 18: "session", 19: "lap", 20: "record", 21: "event", 34: "activity", 206: "field_description",
          207: "developer_data_id", 23: "device_info", 49: "file_creator", 12: "sport", 22: "event_old", 78: "hrv", 147: "x147"}
FIELDS = {
    20: {253: "timestamp", 3: "heart_rate", 5: "distance", 78: "enhanced_altitude", 2: "altitude"},
    18: {253: "timestamp", 2: "start_time", 7: "total_elapsed_time", 8: "total_timer_time", 5: "sport", 6: "sub_sport",
         16: "avg_heart_rate", 17: "max_heart_rate", 0: "event", 1: "event_type", 9: "total_distance"},
    19: {253: "timestamp", 2: "start_time", 7: "total_elapsed_time", 8: "total_timer_time"},
    21: {253: "timestamp", 0: "event", 1: "event_type", 3: "data"},
    34: {253: "timestamp", 0: "total_timer_time", 1: "num_sessions", 2: "type", 5: "local_timestamp"},
    206: {0: "developer_data_index", 1: "field_definition_number", 2: "fit_base_type_id", 3: "field_name", 8: "units",
          14: "native_mesg_num", 15: "native_field_num"},
}


def _read_value(buf, off, fmt, size, size_total, endian):
    if fmt == "s":
        raw = buf[off:off + size_total]
        return raw.split(b"\0")[0].decode("utf-8", "replace")
    n = size_total // size
    vals = struct.unpack_from(endian + fmt * n, buf, off)
    return vals[0] if n == 1 else list(vals)


def decode(path):
    buf = open(path, "rb").read()
    hsize = buf[0]
    data_size = struct.unpack_from("<I", buf, 4)[0]
    end = hsize + data_size
    off = hsize
    defs = {}
    msgs = []
    devdesc = {}      # (dev_idx, field_num) -> dict(name, base, units)
    while off < end:
        h = buf[off]; off += 1
        if h & 0x80:   # compressed timestamp header
            local = (h >> 5) & 0x03
            is_def = False; has_dev = False
        else:
            local = h & 0x0F
            is_def = bool(h & 0x40); has_dev = bool(h & 0x20)
        if is_def:
            off += 1
            arch = buf[off]; off += 1
            endian = ">" if arch else "<"
            gnum = struct.unpack_from(endian + "H", buf, off)[0]; off += 2
            nf = buf[off]; off += 1
            fl = []
            for _ in range(nf):
                fl.append((buf[off], buf[off + 1], buf[off + 2] & 0x1F)); off += 3
            dl = []
            if has_dev:
                nd = buf[off]; off += 1
                for _ in range(nd):
                    dl.append((buf[off], buf[off + 1], buf[off + 2])); off += 3
            defs[local] = (endian, gnum, fl, dl)
        else:
            endian, gnum, fl, dl = defs[local]
            fields = {}
            for fnum, fsize, btype in fl:
                fmt, bsz, inv = BASE.get(btype, ("B", 1, 0xFF))
                v = _read_value(buf, off, fmt, bsz, fsize, endian)
                off += fsize
                fname = FIELDS.get(gnum, {}).get(fnum, fnum)
                if inv is not None and v == inv:
                    v = None
                fields[fname] = v
            dev = {}
            for fnum, fsize, didx in dl:
                info = devdesc.get((didx, fnum))
                btype = info["base"] if info else 13
                fmt, bsz, inv = BASE.get(btype, ("B", 1, 0xFF))
                v = _read_value(buf, off, fmt, bsz, fsize, endian)
                off += fsize
                if inv is not None and v == inv:
                    v = None
                dev[info["name"] if info else f"dev{didx}_{fnum}"] = v
            if gnum == 206:
                devdesc[(fields.get("developer_data_index"), fields.get("field_definition_number"))] = {
                    "name": fields.get("field_name"), "base": (fields.get("fit_base_type_id") or 13) & 0x1F, "units": fields.get("units"),
                    "native_mesg": fields.get("native_mesg_num")}
            msgs.append({"name": GLOBAL.get(gnum, f"g{gnum}"), "global": gnum, "f": fields, "dev": dev})
    return msgs, devdesc
