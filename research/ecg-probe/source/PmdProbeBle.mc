import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

class PmdProbeBle extends BluetoothLowEnergy.BleDelegate {
    const STEP_IDLE = 0;
    const STEP_READ_CP = 1;
    const STEP_EN_CP_IND = 2;
    const STEP_EN_DATA_NOTIF = 3;
    const STEP_EN_HR_NOTIF = 4;
    const STEP_START_ECG = 5;
    const STEP_STREAMING = 6;

    const WAVE_LEN = 130;

    private static var _hrsReg as Boolean = false;
    private static var _pmdReg as Boolean = false;

    private var _hrsSvcUuid as BluetoothLowEnergy.Uuid;
    private var _hrsCharUuid as BluetoothLowEnergy.Uuid;
    private var _pmdSvcUuid as BluetoothLowEnergy.Uuid;
    private var _pmdCpUuid as BluetoothLowEnergy.Uuid;
    private var _pmdDataUuid as BluetoothLowEnergy.Uuid;

    private var _running as Boolean = false;
    private var _scanning as Boolean = false;
    private var _scanStartMs as Number = 0;
    private var _device as BluetoothLowEnergy.Device? = null;

    public var step as Number = STEP_IDLE;
    public var stepStartMs as Number = 0;
    public var runStartMs as Number = 0;
    public var streamStartMs as Number = 0;

    public var stateText as String = "INIT";
    public var deviceName as String = "--";
    public var lastSeenName as String = "";
    public var seenHrCount as Number = 0;
    public var lastErr as String = "";

    public var cpReadStatus as Number? = null;
    public var cpIndStatus as Number? = null;
    public var dataNotifStatus as Number? = null;
    public var hrNotifStatus as Number? = null;
    public var startWrStatus as Number? = null;

    public var cpFeatHex as String = "";
    public var cpRespHex as String = "";

    public var ecgPkts as Number = 0;
    public var lastPktSize as Number = 0;
    public var minPktSize as Number = 0;
    public var maxPktSize as Number = 0;
    public var totalPktBytes as Number = 0;
    public var totalSamples as Number = 0;

    public var hrBpm as Number = 0;
    public var rrCount as Number = 0;

    public var waveBuf as Array<Number>;
    public var waveHead as Number = 0;
    public var waveCount as Number = 0;

    public function initialize() {
        BleDelegate.initialize();
        _hrsSvcUuid = BluetoothLowEnergy.stringToUuid("0000180d-0000-1000-8000-00805f9b34fb");
        _hrsCharUuid = BluetoothLowEnergy.stringToUuid("00002a37-0000-1000-8000-00805f9b34fb");
        _pmdSvcUuid = BluetoothLowEnergy.stringToUuid("fb005c80-02e7-f387-1cad-8acd2d8df0c8");
        _pmdCpUuid = BluetoothLowEnergy.stringToUuid("fb005c81-02e7-f387-1cad-8acd2d8df0c8");
        _pmdDataUuid = BluetoothLowEnergy.stringToUuid("fb005c82-02e7-f387-1cad-8acd2d8df0c8");

        waveBuf = new Array<Number>[WAVE_LEN];
        for (var i = 0; i < WAVE_LEN; i += 1) {
            waveBuf[i] = 0;
        }
    }

    public function start() as Void {
        if (_running) {
            return;
        }
        resetStats();
        _running = true;
        runStartMs = System.getTimer();
        stateText = "REG";

        try {
            BluetoothLowEnergy.setDelegate(self);
            registerNextProfile();
        } catch (ex) {
            lastErr = "BLE start ex";
            stateText = "ERR";
            _running = false;
        }
    }

    public function stop() as Void {
        _running = false;
        if (step == STEP_STREAMING && _device != null) {
            try {
                var dev = _device as BluetoothLowEnergy.Device;
                var svc = dev.getService(_pmdSvcUuid);
                if (svc != null) {
                    var cp = svc.getCharacteristic(_pmdCpUuid);
                    if (cp != null) {
                        cp.requestWrite([0x03, 0x00]b, { :writeType => BluetoothLowEnergy.WRITE_TYPE_WITH_RESPONSE });
                    }
                }
            } catch (exStop) {
            }
        }
        stopScan();
        if (_device != null) {
            try {
                BluetoothLowEnergy.unpairDevice(_device as BluetoothLowEnergy.Device);
            } catch (exUnpair) {
            }
            _device = null;
        }
        step = STEP_IDLE;
    }

    public function restart() as Void {
        stop();
        start();
    }

    private function resetStats() as Void {
        _device = null;
        _scanning = false;
        _scanStartMs = 0;
        step = STEP_IDLE;
        stepStartMs = 0;
        streamStartMs = 0;

        stateText = "INIT";
        deviceName = "--";
        lastSeenName = "";
        seenHrCount = 0;
        lastErr = "";

        cpReadStatus = null;
        cpIndStatus = null;
        dataNotifStatus = null;
        hrNotifStatus = null;
        startWrStatus = null;

        cpFeatHex = "";
        cpRespHex = "";

        ecgPkts = 0;
        lastPktSize = 0;
        minPktSize = 0;
        maxPktSize = 0;
        totalPktBytes = 0;
        totalSamples = 0;

        hrBpm = 0;
        rrCount = 0;

        waveHead = 0;
        waveCount = 0;
        for (var i = 0; i < WAVE_LEN; i += 1) {
            waveBuf[i] = 0;
        }
    }

    private function registerNextProfile() as Void {
        if (!_running) {
            return;
        }
        if (!_hrsReg) {
            var hrsProfile = {
                :uuid => _hrsSvcUuid,
                :characteristics => [
                    {
                        :uuid => _hrsCharUuid,
                        :descriptors => [ BluetoothLowEnergy.cccdUuid() ]
                    }
                ]
            };
            try {
                BluetoothLowEnergy.registerProfile(hrsProfile);
                return;
            } catch (exHrs) {
                _hrsReg = true;
            }
        }
        if (!_pmdReg) {
            var pmdProfile = {
                :uuid => _pmdSvcUuid,
                :characteristics => [
                    {
                        :uuid => _pmdCpUuid,
                        :descriptors => [ BluetoothLowEnergy.cccdUuid() ]
                    },
                    {
                        :uuid => _pmdDataUuid,
                        :descriptors => [ BluetoothLowEnergy.cccdUuid() ]
                    }
                ]
            };
            try {
                BluetoothLowEnergy.registerProfile(pmdProfile);
                return;
            } catch (exPmd) {
                _pmdReg = true;
            }
        }
        beginScan();
    }

    public function onProfileRegister(uuid as BluetoothLowEnergy.Uuid, status as BluetoothLowEnergy.Status) as Void {
        System.println("PROF_REG uuid=" + uuid.toString() + " st=" + status);
        if (status == BluetoothLowEnergy.STATUS_SUCCESS) {
            if (uuid.equals(_hrsSvcUuid)) {
                _hrsReg = true;
            } else if (uuid.equals(_pmdSvcUuid)) {
                _pmdReg = true;
            }
        } else {
            lastErr = "REG st=" + status;
        }
        if (_running) {
            if (_hrsReg && _pmdReg) {
                beginScan();
            } else {
                registerNextProfile();
            }
        }
    }

    private function beginScan() as Void {
        if (!_running || _scanning) {
            return;
        }
        try {
            stateText = "SCAN";
            _scanStartMs = System.getTimer();
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
            _scanning = true;
        } catch (ex) {
            _scanning = false;
            lastErr = "Scan fail";
            stateText = "ERR";
        }
    }

    private function stopScan() as Void {
        if (_scanning) {
            try {
                BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
            } catch (ex) {
            }
            _scanning = false;
        }
    }

    public function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        if (!_running || _device != null) {
            return;
        }

        var polarResult = null as BluetoothLowEnergy.ScanResult?;
        var bestHrResult = null as BluetoothLowEnergy.ScanResult?;
        var bestRssi = -999;

        var res = scanResults.next() as BluetoothLowEnergy.ScanResult?;
        while (res != null) {
            if (advertisesHeartRate(res)) {
                seenHrCount += 1;
                var dName = res.getDeviceName();
                if (dName != null && dName.length() > 0) {
                    lastSeenName = dName;
                    var lower = dName.toLower();
                    if (lower.find("h10") != null || lower.find("polar") != null) {
                        polarResult = res;
                        break;
                    }
                }
                var rssi = res.getRssi();
                if (bestHrResult == null || rssi > bestRssi) {
                    bestHrResult = res;
                    bestRssi = rssi;
                }
            }
            res = scanResults.next() as BluetoothLowEnergy.ScanResult?;
        }

        var chosen = polarResult;
        if (chosen == null && bestHrResult != null && (System.getTimer() - _scanStartMs) >= 6000) {
            chosen = bestHrResult;
        }

        if (chosen != null) {
            var target = chosen as BluetoothLowEnergy.ScanResult;
            var name = target.getDeviceName();
            deviceName = (name != null && name.length() > 0) ? name : "BLE HRM";
            stateText = "PAIR";
            System.println("PAIR " + deviceName + " rssi=" + target.getRssi());
            stopScan();
            try {
                _device = BluetoothLowEnergy.pairDevice(target);
                if (_device == null) {
                    lastErr = "pair null";
                    beginScan();
                }
            } catch (ex) {
                _device = null;
                lastErr = "pair ex";
                beginScan();
            }
        }
    }

    private function advertisesHeartRate(res as BluetoothLowEnergy.ScanResult) as Boolean {
        var uuids = res.getServiceUuids();
        var u = uuids.next() as BluetoothLowEnergy.Uuid?;
        while (u != null) {
            if (u.equals(_hrsSvcUuid)) {
                return true;
            }
            u = uuids.next() as BluetoothLowEnergy.Uuid?;
        }
        return false;
    }

    public function onConnectedStateChanged(device as BluetoothLowEnergy.Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        if (!_running) {
            return;
        }
        System.println("CONN state=" + state);
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            _device = device;
            var dName = device.getName();
            if (dName != null && dName.length() > 0) {
                deviceName = dName;
            }
            startHandshake(device);
        } else if (state == BluetoothLowEnergy.CONNECTION_STATE_DISCONNECTED ||
                   state == BluetoothLowEnergy.CONNECTION_STATE_REJECTED) {
            _device = null;
            step = STEP_IDLE;
            stateText = "DISC";
            if (_running) {
                beginScan();
            }
        }
    }

    private function startHandshake(device as BluetoothLowEnergy.Device) as Void {
        var pmdSvc = device.getService(_pmdSvcUuid);
        if (pmdSvc == null) {
            step = STEP_IDLE;
            stateText = "NO PMD SVC";
            System.println("NO_PMD_SVC on " + deviceName);
            return;
        }
        runStep(STEP_READ_CP);
    }

    private function runStep(nextStep as Number) as Void {
        step = nextStep;
        stepStartMs = System.getTimer();
        var dev = _device;
        if (dev == null) {
            step = STEP_IDLE;
            stateText = "NO DEV";
            return;
        }

        try {
            if (nextStep == STEP_READ_CP) {
                stateText = "GATT 1/5";
                var svc1 = dev.getService(_pmdSvcUuid);
                var cp1 = (svc1 != null) ? svc1.getCharacteristic(_pmdCpUuid) : null;
                if (cp1 == null) {
                    lastErr = "no PMD_CP";
                    stateText = "NO CP";
                    step = STEP_IDLE;
                    return;
                }
                cp1.requestRead();
            } else if (nextStep == STEP_EN_CP_IND) {
                stateText = "GATT 2/5";
                var svc2 = dev.getService(_pmdSvcUuid);
                var cp2 = (svc2 != null) ? svc2.getCharacteristic(_pmdCpUuid) : null;
                var cccd2 = (cp2 != null) ? cp2.getDescriptor(BluetoothLowEnergy.cccdUuid()) : null;
                if (cccd2 == null) {
                    lastErr = "no CP CCCD";
                    runStep(STEP_EN_DATA_NOTIF);
                    return;
                }
                cccd2.requestWrite([0x02, 0x00]b);
            } else if (nextStep == STEP_EN_DATA_NOTIF) {
                stateText = "GATT 3/5";
                var svc3 = dev.getService(_pmdSvcUuid);
                var data3 = (svc3 != null) ? svc3.getCharacteristic(_pmdDataUuid) : null;
                var cccd3 = (data3 != null) ? data3.getDescriptor(BluetoothLowEnergy.cccdUuid()) : null;
                if (cccd3 == null) {
                    lastErr = "no DATA CCCD";
                    stateText = "NO DATA";
                    step = STEP_IDLE;
                    return;
                }
                cccd3.requestWrite([0x01, 0x00]b);
            } else if (nextStep == STEP_EN_HR_NOTIF) {
                stateText = "GATT 4/5";
                var svc4 = dev.getService(_hrsSvcUuid);
                var hr4 = (svc4 != null) ? svc4.getCharacteristic(_hrsCharUuid) : null;
                var cccd4 = (hr4 != null) ? hr4.getDescriptor(BluetoothLowEnergy.cccdUuid()) : null;
                if (cccd4 == null) {
                    runStep(STEP_START_ECG);
                    return;
                }
                cccd4.requestWrite([0x01, 0x00]b);
            } else if (nextStep == STEP_START_ECG) {
                stateText = "GATT 5/5";
                var svc5 = dev.getService(_pmdSvcUuid);
                var cp5 = (svc5 != null) ? svc5.getCharacteristic(_pmdCpUuid) : null;
                if (cp5 == null) {
                    lastErr = "no PMD_CP";
                    stateText = "NO CP";
                    step = STEP_IDLE;
                    return;
                }
                var cmd = [0x02, 0x00, 0x00, 0x01, 0x82, 0x00, 0x01, 0x01, 0x0E, 0x00]b;
                cp5.requestWrite(cmd, { :writeType => BluetoothLowEnergy.WRITE_TYPE_WITH_RESPONSE });
            }
        } catch (ex) {
            lastErr = "step " + nextStep + " ex";
            System.println("GATT_EX step=" + nextStep + " msg=" + ex.getErrorMessage());
            stateText = "GATT ERR";
            step = STEP_IDLE;
        }
    }

    public function onCharacteristicRead(characteristic as BluetoothLowEnergy.Characteristic, status as BluetoothLowEnergy.Status, value as Lang.ByteArray) as Void {
        if (!_running) {
            return;
        }
        if (step == STEP_READ_CP && characteristic.getUuid().equals(_pmdCpUuid)) {
            cpReadStatus = status;
            cpFeatHex = toHex(value, 8);
            System.println("CP_READ st=" + status + " len=" + value.size() + " hex=" + cpFeatHex);
            runStep(STEP_EN_CP_IND);
        }
    }

    public function onDescriptorWrite(descriptor as BluetoothLowEnergy.Descriptor, status as BluetoothLowEnergy.Status) as Void {
        if (!_running) {
            return;
        }
        System.println("DESC_WR step=" + step + " st=" + status);
        if (step == STEP_EN_CP_IND) {
            cpIndStatus = status;
            runStep(STEP_EN_DATA_NOTIF);
        } else if (step == STEP_EN_DATA_NOTIF) {
            dataNotifStatus = status;
            runStep(STEP_EN_HR_NOTIF);
        } else if (step == STEP_EN_HR_NOTIF) {
            hrNotifStatus = status;
            runStep(STEP_START_ECG);
        }
    }

    public function onCharacteristicWrite(characteristic as BluetoothLowEnergy.Characteristic, status as BluetoothLowEnergy.Status) as Void {
        if (!_running) {
            return;
        }
        if (step == STEP_START_ECG && characteristic.getUuid().equals(_pmdCpUuid)) {
            startWrStatus = status;
            System.println("START_WR st=" + status);
            if (status == BluetoothLowEnergy.STATUS_SUCCESS) {
                step = STEP_STREAMING;
                stepStartMs = System.getTimer();
                streamStartMs = stepStartMs;
                stateText = "STREAM";
            } else {
                step = STEP_IDLE;
                stateText = "WR FAIL " + status;
            }
        }
    }

    public function onCharacteristicChanged(characteristic as BluetoothLowEnergy.Characteristic, value as Lang.ByteArray) as Void {
        if (!_running) {
            return;
        }
        var uuid = characteristic.getUuid();
        if (uuid.equals(_pmdDataUuid)) {
            handlePmdData(value);
        } else if (uuid.equals(_pmdCpUuid)) {
            cpRespHex = toHex(value, 10);
            System.println("CP_IND len=" + value.size() + " " + cpRespHex);
        } else if (uuid.equals(_hrsCharUuid)) {
            handleHrsData(value);
        }
    }

    private function handlePmdData(value as Lang.ByteArray) as Void {
        var sz = value.size();
        ecgPkts += 1;
        lastPktSize = sz;
        totalPktBytes += sz;
        if (minPktSize == 0 || sz < minPktSize) {
            minPktSize = sz;
        }
        if (sz > maxPktSize) {
            maxPktSize = sz;
        }

        if (ecgPkts <= 5) {
            System.println("ECG_PKT #" + ecgPkts + " len=" + sz + " hdr=" + toHex(value, 12));
        } else if ((ecgPkts % 10) == 0) {
            var freeKb = System.getSystemStats().freeMemory / 1024;
            System.println("ECG_STAT pkts=" + ecgPkts + " sz=" + minPktSize + ".." + maxPktSize +
                " samp=" + totalSamples + " free=" + freeKb + "K");
        }

        // Polar PMD ECG frame: byte[0]=0x00 (ECG), bytes[1..8]=timestamp, byte[9]=0x00 (uncompressed)
        if (sz >= 13 && (value[0] & 0xFF) == 0 && (value[9] & 0xFF) == 0) {
            var idx = 10;
            while (idx + 2 < sz) {
                var raw = (value[idx] & 0xFF) |
                          ((value[idx + 1] & 0xFF) << 8) |
                          ((value[idx + 2] & 0xFF) << 16);
                if (raw >= 0x800000) {
                    raw -= 0x1000000;
                }
                waveBuf[waveHead] = raw;
                waveHead = (waveHead + 1) % WAVE_LEN;
                if (waveCount < WAVE_LEN) {
                    waveCount += 1;
                }
                totalSamples += 1;
                idx += 3;
            }
        }
    }

    private function handleHrsData(bytes as Lang.ByteArray) as Void {
        if (bytes.size() < 2) {
            return;
        }
        var idx = 0;
        var flags = bytes[idx] & 0xFF;
        idx += 1;

        var hr16 = (flags & 0x01) != 0;
        var energyPresent = (flags & 0x08) != 0;
        var rrPresent = (flags & 0x10) != 0;

        if (hr16) {
            if (idx + 1 >= bytes.size()) {
                return;
            }
            hrBpm = (bytes[idx] & 0xFF) | ((bytes[idx + 1] & 0xFF) << 8);
            idx += 2;
        } else {
            hrBpm = bytes[idx] & 0xFF;
            idx += 1;
        }

        if (energyPresent) {
            idx += 2;
        }
        if (rrPresent) {
            while (idx + 1 < bytes.size()) {
                rrCount += 1;
                idx += 2;
            }
        }
    }

    private function toHex(bytes as Lang.ByteArray, maxBytes as Number) as String {
        var n = bytes.size();
        if (n > maxBytes) {
            n = maxBytes;
        }
        var hex = "0123456789ABCDEF";
        var out = "";
        for (var i = 0; i < n; i += 1) {
            var b = bytes[i] & 0xFF;
            var hi = (b >> 4) & 0x0F;
            var lo = b & 0x0F;
            var sHi = hex.substring(hi, hi + 1);
            var sLo = hex.substring(lo, lo + 1);
            if (sHi != null && sLo != null) {
                out += sHi + sLo;
            }
        }
        return out;
    }
}
