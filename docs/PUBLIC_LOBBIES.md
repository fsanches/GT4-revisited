# Proposal for discussion — opt-in public lobbies

## The problem

I open Online battle on a TV with a controller. I have a compatible disc and time for a race, but I don't know anyone who is playing right now. I can create a session or type a code. Neither tells me whether another driver wants company. When I checked Discord, I found just one invitation and couldn't tell whether the race was still open.

Two people can be looking for a race at the same time, each waiting in a separate lobby. A public invitation should let them find each other without arranging the race elsewhere.

## The smallest useful change

Keep **Create session** invite-only by default. Once in the lobby, the host can choose **List publicly** and confirm that anyone with a compatible game can join. The host can choose **Stop listing** at any time.

Add **Browse public races** beside **Join with code**. Show only compatible, joinable sessions. A row might read *Suzuka · 2 of 6 · Waiting*. Selecting it starts the existing join flow with no typing. If there are no matches, offer **Create session** and explain how to list it.

The existing code still works for friends using a compatible, unmodified client. LAN discovery stays unchanged. Older clients won't advertise or browse automatically.

## What the relay would need

The current relay connects players who already have an invitation. A client-only change cannot tell which hosts welcome strangers. Could the shared engine and relay support an optional directory of explicitly listed sessions?

- Advertise directory support before showing the feature. With an older relay, keep today's flow.
- Only the session owner can publish, refresh or remove a listing. Tie it to the live session and expire it if the host disconnects or stops refreshing.
- Use an opaque, short-lived listing ID for selection. Return only the information needed to choose a race and check compatibility. Keep private codes, IP addresses and player identifiers out of browse results.
- Recheck visibility, capacity, game version and disc compatibility when joining. If a race fills or starts, refresh the list and explain what changed.
- Hide full and racing sessions. Restore a listing when the host returns to the lobby only if public visibility remains enabled. Stopping discovery must invalidate outstanding public invitations without kicking existing drivers.
- Bound result sizes and rate-limit publishing, browsing and joining. Reuse normal connection and race handling.

## How to validate a prototype

1. On a test relay, create two compatible sessions. Publish one. A third client sees only that one and joins using a controller.
2. Stop listing while a guest has the browser open. The stale entry cannot be used to join. The original private invite still works.
3. Test a full grid, an incompatible disc, a host crash and a race starting during selection. Verify that stale entries disappear.
4. Test an older client joining by code and a newer client using a relay without discovery support.

## Questions for maintainers

Would you be open to hosting opt-in listings on the existing relay? Should the first implementation live in GT3 Revisited's shared networking layer, with a separate GT4 UI change? What operational limits would make a small trial practical?

This proposal covers discovery only. It does not require a new account, a separate website, ranked matchmaking or a dedicated race server.
