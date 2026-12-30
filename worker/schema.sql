CREATE TABLE IF NOT EXISTS devices (
  device_hash TEXT PRIMARY KEY,
  first_seen INTEGER NOT NULL,
  last_seen INTEGER NOT NULL,
  version TEXT NOT NULL,
  version_code INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_devices_last_seen ON devices(last_seen);

CREATE TABLE IF NOT EXISTS unique_devices (
  device_hash TEXT PRIMARY KEY,
  first_seen INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS device_daily (
  device_hash TEXT NOT NULL,
  day TEXT NOT NULL,
  version TEXT NOT NULL,
  version_code INTEGER NOT NULL,
  PRIMARY KEY (device_hash, day)
);

CREATE INDEX IF NOT EXISTS idx_device_daily_day ON device_daily(day);
