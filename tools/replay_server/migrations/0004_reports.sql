-- Test mode's reports: what a player changed on the sliders and what they said of it. Only administrators can read them.
CREATE TABLE reports (
  id TEXT PRIMARY KEY, uid TEXT NOT NULL, owner TEXT NOT NULL, created INTEGER NOT NULL, class TEXT NOT NULL, drives TEXT NOT NULL,
  report TEXT NOT NULL
);
CREATE INDEX reports_created ON reports (created);
CREATE TABLE reports_sent (uid TEXT NOT NULL, day INTEGER NOT NULL, n INTEGER NOT NULL, PRIMARY KEY (uid, day));
CREATE INDEX reports_sent_day ON reports_sent (day);
