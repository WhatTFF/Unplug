CREATE TABLE IF NOT EXISTS unique_devices (
  device_hash TEXT PRIMARY KEY,
  first_seen INTEGER NOT NULL
);

INSERT OR IGNORE INTO unique_devices (device_hash, first_seen)
SELECT device_hash, first_seen FROM devices;

INSERT OR IGNORE INTO unique_devices (device_hash, first_seen)
SELECT device_hash, (CAST(strftime('%s', day) AS INTEGER) * 1000)
FROM device_daily;
