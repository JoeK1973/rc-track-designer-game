-- What's shared. ready: 0 while its file is still arriving.
CREATE TABLE replays (
  id TEXT PRIMARY KEY, uid TEXT NOT NULL, owner TEXT NOT NULL, replay TEXT NOT NULL, created INTEGER NOT NULL, ready INTEGER NOT NULL DEFAULT 0,
  bytes INTEGER NOT NULL, driven INTEGER NOT NULL, what TEXT NOT NULL, title TEXT NOT NULL, track TEXT NOT NULL, class TEXT NOT NULL,
  seconds REAL NOT NULL, cars INTEGER NOT NULL, best REAL, setup INTEGER NOT NULL, test INTEGER NOT NULL, version TEXT NOT NULL,
  UNIQUE (uid, replay)
);
CREATE INDEX by_created ON replays (created);
CREATE INDEX by_track ON replays (track, created);
CREATE INDEX by_uid ON replays (uid, created);
CREATE INDEX unfinished ON replays (created) WHERE ready = 0;

-- How many each player has sent today (deleting them doesn't give any back).
CREATE TABLE sent (uid TEXT NOT NULL, day INTEGER NOT NULL, n INTEGER NOT NULL, PRIMARY KEY (uid, day));
CREATE INDEX sent_day ON sent (day);

-- How much is kept: for each player, and '*' for everyone. Kept by the database
-- itself, so that it can't come apart from what's there (and is quick to read).
CREATE TABLE used (who TEXT PRIMARY KEY, bytes INTEGER NOT NULL);
INSERT INTO used VALUES ('*', 0);
CREATE TRIGGER came AFTER INSERT ON replays BEGIN
  INSERT INTO used VALUES (NEW.uid, NEW.bytes) ON CONFLICT (who) DO UPDATE SET bytes = bytes + NEW.bytes;
  UPDATE used SET bytes = bytes + NEW.bytes WHERE who = '*';
  INSERT INTO sent VALUES (NEW.uid, NEW.created / 86400000, 1) ON CONFLICT (uid, day) DO UPDATE SET n = n + 1;
END;
CREATE TRIGGER went AFTER DELETE ON replays BEGIN
  UPDATE used SET bytes = bytes - OLD.bytes WHERE who IN (OLD.uid, '*');
END;
