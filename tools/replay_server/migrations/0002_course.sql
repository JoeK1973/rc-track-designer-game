-- The very same track and layout (and way round), so that laps can be set against each
-- other: SharedReplay.course_of in the game. '' in ones shared before this.
ALTER TABLE replays ADD COLUMN course TEXT NOT NULL DEFAULT '';
CREATE INDEX by_course ON replays (course, class, best);
