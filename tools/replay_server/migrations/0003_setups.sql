-- Shared setup sheets: small enough to be kept here whole. Sharing one again under the same name replaces it.
CREATE TABLE setups (
  id TEXT PRIMARY KEY, uid TEXT NOT NULL, owner TEXT NOT NULL, created INTEGER NOT NULL, name TEXT NOT NULL, class TEXT NOT NULL,
  track TEXT NOT NULL, title TEXT NOT NULL, note TEXT NOT NULL, setup TEXT NOT NULL, version TEXT NOT NULL,
  UNIQUE (uid, class, name)
);
CREATE INDEX setups_created ON setups (created);
CREATE INDEX setups_class ON setups (class, created);
CREATE TABLE setups_sent (uid TEXT NOT NULL, day INTEGER NOT NULL, n INTEGER NOT NULL, PRIMARY KEY (uid, day));
CREATE INDEX setups_sent_day ON setups_sent (day);
-- How many there are (so that they needn't be counted every time).
CREATE TABLE setups_kept (n INTEGER NOT NULL);
INSERT INTO setups_kept VALUES (0);
CREATE TRIGGER setup_came AFTER INSERT ON setups BEGIN UPDATE setups_kept SET n = n + 1; END;
CREATE TRIGGER setup_went AFTER DELETE ON setups BEGIN UPDATE setups_kept SET n = n - 1; END;
