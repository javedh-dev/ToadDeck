#!/bin/bash
# Probe Portronics Toad mouse: identity, transport, HID report descriptor.
OUT="$(cd "$(dirname "$0")" && pwd)/probe-output.txt"
{
echo "=== macOS ==="; sw_vers
echo; echo "=== USB tree (2.4G dongle) ==="
system_profiler SPUSBDataType 2>/dev/null
echo; echo "=== Bluetooth ==="
system_profiler SPBluetoothDataType 2>/dev/null | sed -n '1,150p'
echo; echo "=== HID devices ==="
ioreg -r -c IOHIDDevice -l -w0 | grep -E '"(Product|Manufacturer|VendorID|ProductID|Transport|PrimaryUsagePage|PrimaryUsage|DeviceUsagePairs|MaxInputReportSize|MaxOutputReportSize|MaxFeatureReportSize|ReportDescriptor|LocationID)" ='
} > "$OUT" 2>&1
echo "Wrote $OUT"
