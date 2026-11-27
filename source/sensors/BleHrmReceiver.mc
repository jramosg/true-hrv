import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

class BleHrmReceiver extends BluetoothLowEnergy.BleDelegate {
    private static var _profileRegistered as Boolean = false;

    private var _hrsServiceUuid as BluetoothLowEnergy.Uuid;
    private var _hrmCharUuid as BluetoothLowEnergy.Uuid;
    private var _listener as SensorManager;

    private var _running as Boolean = false;
    private var _scanning as Boolean = false;
    private var _gattBusy as Boolean = false;
    private var _device as BluetoothLowEnergy.Device? = null;
    private var _preferredName as String = "";
    private var _deviceName as String = "BLE HRM";
    private var _noRrPackets as Number = 0;
    private var _emittedNoRrError as Boolean = false;

    public function initialize(listener as SensorManager) {
        BleDelegate.initialize();
        _listener = listener;
        _hrsServiceUuid = BluetoothLowEnergy.stringToUuid("0000180d-0000-1000-8000-00805f9b34fb");
        _hrmCharUuid = BluetoothLowEnergy.stringToUuid("00002a37-0000-1000-8000-00805f9b34fb");
    }

    public function start(preferredName as String) as Boolean {
        if (_running) {
            return true;
        }
        _preferredName = preferredName;
        _device = null;
        _gattBusy = false;
        _noRrPackets = 0;
        _emittedNoRrError = false;
        _running = true;

        try {
            BluetoothLowEnergy.setDelegate(self);
            if (!_profileRegistered) {
                var profile = {
                    :uuid => _hrsServiceUuid,
                    :characteristics => [
                        {
                            :uuid => _hrmCharUuid,
                            :descriptors => [ BluetoothLowEnergy.cccdUuid() ]
                        }
                    ]
                };
                try {
                    BluetoothLowEnergy.registerProfile(profile);
                } catch (regEx) {
                    _profileRegistered = true;
                    beginScan();
                }
            } else {
                beginScan();
            }
            return true;
        } catch (ex) {
            _running = false;
            return false;
        }
    }

    public function isRunning() as Boolean {
        return _running;
    }

    public function stop() as Void {
        _running = false;
        stopScan();
        if (_device != null) {
            try {
                BluetoothLowEnergy.unpairDevice(_device as BluetoothLowEnergy.Device);
            } catch (ex) {
            }
            _device = null;
        }
        _gattBusy = false;
    }

    public function getDeviceLabel() as String {
        return _deviceName;
    }

    private function beginScan() as Void {
        if (!_running || _scanning) {
            return;
        }
        try {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
            _scanning = true;
        } catch (ex) {
            _scanning = false;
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

    public function onProfileRegister(uuid as BluetoothLowEnergy.Uuid, status as BluetoothLowEnergy.Status) as Void {
        if (uuid.equals(_hrsServiceUuid) && status == BluetoothLowEnergy.STATUS_SUCCESS) {
            _profileRegistered = true;
            if (_running) {
                beginScan();
            }
        }
    }

    public function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        if (!_running || _device != null) {
            return;
        }

        var bestResult = null as BluetoothLowEnergy.ScanResult?;
        var bestRssi = -999;

        var res = scanResults.next() as BluetoothLowEnergy.ScanResult?;
        while (res != null) {
            if (advertisesHeartRate(res)) {
                var devName = res.getDeviceName();
                if (_preferredName.length() > 0 && devName != null && devName.equals(_preferredName)) {
                    bestResult = res;
                    break;
                }
                var rssi = res.getRssi();
                if (bestResult == null || rssi > bestRssi) {
                    bestResult = res;
                    bestRssi = rssi;
                }
            }
            res = scanResults.next() as BluetoothLowEnergy.ScanResult?;
        }

        if (bestResult != null) {
            var chosen = bestResult as BluetoothLowEnergy.ScanResult;
            var name = chosen.getDeviceName();
            _deviceName = (name != null && name.length() > 0) ? name : "BLE HRM";
            stopScan();
            try {
                _device = BluetoothLowEnergy.pairDevice(chosen);
            } catch (ex) {
                _device = null;
                beginScan();
            }
        }
    }

    public function onConnectedStateChanged(device as BluetoothLowEnergy.Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        if (!_running) {
            return;
        }
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            _device = device;
            var dName = device.getName();
            if (dName != null && dName.length() > 0) {
                _deviceName = dName;
            }
            enableHrNotifications(device);
        } else if (state == BluetoothLowEnergy.CONNECTION_STATE_DISCONNECTED) {
            _device = null;
            _gattBusy = false;
            _listener.onBleDisconnected();
            if (_running) {
                beginScan();
            }
        }
    }

    public function onDescriptorWrite(descriptor as BluetoothLowEnergy.Descriptor, status as BluetoothLowEnergy.Status) as Void {
        _gattBusy = false;
        if (_running && status == BluetoothLowEnergy.STATUS_SUCCESS) {
            _listener.onBleConnected(_deviceName);
        }
    }

    public function onCharacteristicChanged(characteristic as BluetoothLowEnergy.Characteristic, value as Lang.ByteArray) as Void {
        if (!_running) {
            return;
        }
        if (!characteristic.getUuid().equals(_hrmCharUuid) || value.size() < 2) {
            return;
        }
        parseHeartRateMeasurement(value);
    }

    private function advertisesHeartRate(res as BluetoothLowEnergy.ScanResult) as Boolean {
        var uuids = res.getServiceUuids();
        var u = uuids.next() as BluetoothLowEnergy.Uuid?;
        while (u != null) {
            if (u.equals(_hrsServiceUuid)) {
                return true;
            }
            u = uuids.next() as BluetoothLowEnergy.Uuid?;
        }
        return false;
    }

    private function enableHrNotifications(device as BluetoothLowEnergy.Device) as Void {
        if (_gattBusy) {
            return;
        }
        try {
            var service = device.getService(_hrsServiceUuid);
            if (service == null) {
                return;
            }
            var hrChar = service.getCharacteristic(_hrmCharUuid);
            if (hrChar == null) {
                return;
            }
            var cccd = hrChar.getDescriptor(BluetoothLowEnergy.cccdUuid());
            if (cccd != null) {
                _gattBusy = true;
                cccd.requestWrite([0x01, 0x00]b);
            }
        } catch (ex) {
            _gattBusy = false;
        }
    }

    private function parseHeartRateMeasurement(bytes as Lang.ByteArray) as Void {
        var idx = 0;
        var flags = bytes[idx];
        idx += 1;

        var hr16 = (flags & 0x01) != 0;
        var energyPresent = (flags & 0x08) != 0;
        var rrPresent = (flags & 0x10) != 0;

        var hrBpm = 0;
        if (hr16) {
            if (idx + 1 >= bytes.size()) {
                return;
            }
            hrBpm = bytes[idx] | (bytes[idx + 1] << 8);
            idx += 2;
        } else {
            if (idx >= bytes.size()) {
                return;
            }
            hrBpm = bytes[idx];
            idx += 1;
        }

        if (energyPresent) {
            idx += 2;
        }

        if (!rrPresent || idx + 1 >= bytes.size()) {
            _noRrPackets += 1;
            if (_noRrPackets >= 15 && !_emittedNoRrError) {
                _emittedNoRrError = true;
                _listener.onBleNoRrIntervals(_deviceName);
            }
            return;
        }

        _noRrPackets = 0;
        _emittedNoRrError = false;

        while (idx + 1 < bytes.size()) {
            var rawRr = bytes[idx] | (bytes[idx + 1] << 8);
            idx += 2;
            var rrMs = (rawRr.toFloat() * 1000.0f) / 1024.0f;
            _listener.onBleBeat(hrBpm, rrMs);
        }
    }
}
