# Shared replays

A Cloudflare Worker (`src/index.js`) that keeps the replays players share. The files are in R2, the list of
them in D1. Players use their ordinary RC Track Designer account: the game sends its Firebase ID token, and
the Worker checks Google signed it for this project. No passwords or secret keys are kept here.

The game's side: `scripts/replay_cloud.gd` (asking), `scripts/shared_replay.gd` (what's sent, and checking what
comes), `shared_replays_page.gd` and `share_replay_page.gd`. The Worker's address is in `data/replay_server.json`;
while that's empty, sharing is hidden in the game.

## Limits (`wrangler.jsonc`)

R2 is free up to 10 GB and can't be told to stop there, so the Worker stops taking replays at 9 GB in all. Each player
has 50 MB and 30 a day; one replay is 20 MB at most. The free Workers plan stops at 100,000 requests a day, which
also keeps R2's own operations within what's free. Each count is changed in the same step as the list, by the database.

An administrator (`role: "admin"` in their Firestore profile, as on the website) can delete anyone's.

Setup sheets are shared here as well (`/setups`): each is a row in D1, with no file. 50 each, 60 a day, 20,000 in all.
The game's side of those: `shared_setups_page.gd` and `share_setup_page.gd`.

Test mode's reports come here too (`/reports`): a row in D1 each, 30 a day each and 10,000 in all. Anyone signed in can send one; only
administrators can read or delete them, on the website's Admin page, which compares them. What's in one: `sent` in `scripts/tester.gd`.

## Trying it

    npm install
    npm test            # its own checks, with pretend storage, keys and players
    npm run pretend     # leaves the pretend one running for the game: see tools/sharing_test.gd

Nothing leaves the computer in either.

## It's live

Since 28 Dec 2026, at https://rc-shared-replays.rc-shared-replays.workers.dev, on Joe's Cloudflare account. To change it: `npm test`, then
(with Joe's OK) `npx wrangler deploy`. A change to the list's shape is a new file in `migrations/`, never an edit to an old one.

## How it was put live

    npx wrangler login --scopes account:read user:read workers:write workers_scripts:write d1:write
    npx wrangler r2 bucket create rc-shared-replays
    npx wrangler d1 create rc-shared-replays         # its id goes in wrangler.jsonc
    npx wrangler d1 migrations apply rc-shared-replays --remote
    npx wrangler deploy                              # its address goes in data/replay_server.json

Leave the bucket private: players only ever get at it through the Worker.
