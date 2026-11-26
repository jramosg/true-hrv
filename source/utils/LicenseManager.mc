import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Time;

module LicenseManager {
    // Set to true only if distributing outside Garmin Connect IQ Paid Store
    // with an external license-key checkout (e.g., Gumroad / KiezelPay).
    const ENABLE_LICENSE_GATE = false;
    const TRIAL_DAYS = 14;
    const KEY_FIRST_LAUNCH = "truehrv_first_launch_ts";

    function ensureTrialStarted() as Void {
        try {
            var existing = Storage.getValue(KEY_FIRST_LAUNCH);
            if (!(existing instanceof Number)) {
                Storage.setValue(KEY_FIRST_LAUNCH, Time.now().value());
            }
        } catch (ex) {
        }
    }

    function isProUnlocked() as Boolean {
        if (!ENABLE_LICENSE_GATE) {
            return true;
        }
        var key = AppConfig.getLicenseKey();
        if (isValidKeyFormat(key)) {
            return true;
        }
        return isTrialActive();
    }

    function isTrialActive() as Boolean {
        return getTrialDaysRemaining() > 0;
    }

    function getTrialDaysRemaining() as Number {
        ensureTrialStarted();
        try {
            var firstTs = Storage.getValue(KEY_FIRST_LAUNCH);
            if (firstTs instanceof Number) {
                var elapsedSec = Time.now().value() - (firstTs as Number);
                var elapsedDays = elapsedSec / 86400;
                var rem = TRIAL_DAYS - elapsedDays;
                return (rem > 0) ? rem : 0;
            }
        } catch (ex) {
        }
        return TRIAL_DAYS;
    }

    // Deterministic offline check: format THRV-XXXX-XXXX where checksum matches
    function isValidKeyFormat(key as String) as Boolean {
        if (key.length() != 14) {
            return false;
        }
        var prefix = key.substring(0, 5);
        if (prefix == null || !prefix.equals("THRV-")) {
            return false;
        }
        var chars = key.toCharArray();
        if (chars[9] != '-') {
            return false;
        }
        var sum = 0;
        for (var i = 5; i < 14; i++) {
            if (i == 9) {
                continue;
            }
            var code = chars[i].toNumber();
            var isAlnum = (code >= 48 && code <= 57) || (code >= 65 && code <= 90);
            if (!isAlnum) {
                return false;
            }
            if (i < 12) {
                sum += code;
            }
        }
        var expected1 = 65 + (sum % 26);
        var expected2 = 48 + (sum % 10);
        return (chars[12].toNumber() == expected1) && (chars[13].toNumber() == expected2);
    }
}
