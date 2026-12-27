# WireGuard Dashboard — Changelog

The built-in updater, installer and `wgpanel` CLI pull from this repository
(`vtajook/wireguard-dashboard`). Set `WG_PANEL_REPO=owner/repo` in `.env` to use another one.

## 2026-12-27 — Single-user window in Persian (2.8.10)

- The Single-user (one device per config) window, its button and its messages are now translated to Persian.

## 2026-12-27 — bulk delete on nodes (2.8.9)

- "Delete selected" now works on node interfaces too (it was always off there). The panel removes each selected user from the node and from the database.

## 2026-12-27 — speed limit only for unlimited plans (2.8.8)

- The stepped speed limit now applies only to users with an unlimited plan (no data limit). Users with a data (volume) plan are never slowed down; anyone of them limited now is freed within a minute.

## 2026-12-27 — live speed on every tab (2.8.7)

- Fixed: the paged peers list could keep serving old rows for most users (the cache compared only the start and end of the list), so their traffic did not move and no live speed showed. The whole list is compared now.
- Live speed is shown for every online user (also 0 when idle), on all tabs and sort orders.

## 2026-12-27 — users list: live speed, right download/upload, no flicker (2.8.6)

- Each user card shows its live speed under the traffic (↓ download ↑ upload), worked out from the counters between refreshes.
- Download and upload were swapped in the traffic box: "MB down" showed the server's received bytes (the user's upload). Now download = what the user downloaded (the number usage counts).
- The list no longer flickers every few seconds: cards are only moved when their order changes, and text, tags and the pager are only rewritten when they really changed (rewriting the same text re-ran the Persian translation each time).

## 2026-12-27 — plan length shown next to days left (2.8.5)

- Users list: the timer shows the plan length and the days left together, e.g. "90/23 days left" = a 90-day plan with 23 days left ("۹۰/۲۳ روز مانده" in Persian).

## 2026-12-27 — main server: same fix for configs that connect but pass no data (2.8.4)

- The main server now also removes, every minute, any blackhole route on an address that belongs to an active user (same problem as 2.8.3 on nodes: a new user getting the address of a disabled or deleted one). Blocked users stay blocked.

## 2026-12-26 — node: new configs that connect but pass no data (2.8.3)

- Node agent: when a user was disabled, the node blocked their address (blackhole route). If that address was later given to a new user, or the user was turned back on another way, the block stayed: the config showed a handshake but no data. The node now removes the block when a user is added, and every minute removes any block on an address that belongs to an active user (existing broken configs heal by themselves after the node update).

## 2026-12-26 — list of limited users (2.8.2)

- Speed limit window: "Show limited users" lists each limited user with this month's usage, total usage, which month of the plan they are in (e.g. 3 / 5) and their speed. Also returned by `GET /api/fair_use` as `limited`.

## 2026-12-26 — stepped limit set automatically (2.8.1)

- After this update the speed limit is switched on once, by itself: monthly, 70 GB → 3 Mbit/s, 100 GB → 2, 130 GB → 1.5. It runs a single time; changes you make later in the panel are kept.

## 2026-12-26 — stepped fair-use speed limit (2.8.0)

- Speed limit now has steps: the more a user downloads, the lower the speed (for example 70 GB → 3 Mbit/s, 100 GB → 2, 130 GB → 1.5). Up to 6 steps, decimals allowed (min 0.5 Mbit/s). Works per month or per whole plan, on the main server and on nodes. Old single-step settings keep working.
- Node agent: `/api/ratelimit` takes per-user speeds (`limits`). Update the node; an old node agent limits everyone to the lowest speed in use until then.

## 2026-12-26 — network tuning no longer resets the NIC every 5 minutes (2.7.1)

- `wg-net-tune.sh`: the 5-minute RPS job ran `ethtool -L <nic> combined <max>` every time. On drivers that reset the NIC for that (vmxnet3 on VMware, some others) the server lost its network for a few seconds every 5 minutes. It now changes the queue count only when it differs. Run the tuning script again on servers that already have it.

## 2026-12-26 — dashboard counts and traffic include nodes correctly (2.7.0)

- Dashboard users card: node users counted as online only when they really are (last handshake within 3 minutes, from the node runtime); before, every enabled node user showed online. "Offline" now means everyone who is not online (blocked included), so online + offline = total, the same as the users page.
- Dashboard Network I/O has a **Total / Nodes / Local** switch (default Total). Node traffic is measured on the nodes' WireGuard interfaces from the runtime snapshot the panel already keeps.

## 2026-12-26 — node uses its own address (2.6.9)

- Node agent: the public IP comes from the server's own network address; an internet lookup happens only when that address is private (server behind NAT).

## 2026-12-26 — node pages load fast (2.6.8)

- Node agent: the public IPv4/IPv6 were looked up on the internet on every `/api/interfaces` and `/api/health` call (2 s timeout each, longer when the lookup site is blocked); they are cached now (1 hour; falls back to the server's own address). Update the node.
- Panel: the node's ports and public IP are cached for a minute on the users page, and the node peer list is reused for 25 s (any change still refreshes it), so changing a filter or sort is instant.

## 2026-12-26 — node users page: fast, real online count (2.6.7)

- The node users page now reads online state and counters from the node's light runtime view (last handshake within 3 minutes = online, like the main server) instead of asking the node to ping every user. The page loads quickly and shows who is online. Old node agents without the runtime view still use the old way.

## 2026-12-26 — node users page showed everyone offline (2.6.6)

- Node agent: online detection pinged every peer one after another (about a second for each offline peer), so on a busy node the peer list took longer than the panel waited and every user showed offline with 0 online. Now only peers with a recent handshake are pinged, in parallel. Update the node from Update Center.
- Panel waits up to 20 s for a node's peer list.

## 2026-12-26 — GET /api/iface/<old id> for moved interfaces (2.6.5)

- `GET /api/iface/<id>` answers for an interface that was moved to a node (old id and name, address, port, client endpoint), for bots that read interface details by id.

## 2026-12-26 — bots find moved interfaces by name (2.6.4)

- `/api/get-interfaces` keeps listing an interface that was moved to a node under its old id and name (with `moved_to_node`), so bots that look up "wg1" by name keep creating users; the create request goes to the node. `/api/iface/<old id>/available_ips` answers for the moved interface too.

## 2026-12-26 — simple full install for panel and node (2.6.3)

- Panel install now asks only: domain (optional), port, admin username and password. With a domain it gets a Let's Encrypt certificate and starts on HTTPS (renewals restart the panel). The admin account is created for you; no register page or setup token.
- Panel and node installs apply the network tuning that fixed the speed problems: large UDP buffers (no more `UdpSndbufErrors` drops), bigger backlog/NAPI budget, 1M conntrack entries and shorter UDP timeouts, BBR + fq, RPS/RFS/XPS on every interface (re-applied every 5 minutes for new wg/gre/tun interfaces), longer tx queues, and log size limits (journald 500M, syslog rotates at 500M). The same script runs alone on any server: `bash <(curl -fsSL https://raw.githubusercontent.com/vtajook/wireguard-dashboard/main/scripts/wg-net-tune.sh)`.

## 2026-12-26 — node menu in the main installer (2.6.2)

- `install.sh` option **3) Node menu** opens the full node manager (status, update, backup, uninstall). Option 2 stays the one-step automatic node install.

## 2026-12-26 — node install from the main installer, no questions (2.6.1)

- `install.sh` now opens with a menu: **1) panel**, **2) node**. Option 2 installs the node agent with no questions, creates its API key, and prints the Node URL and key to paste in Nodes → Add node. Optionally the node port is opened only to the panel server's IP. Same thing without the menu: `install.sh node PANEL_IP`.
- `node.sh --auto [--panel-ip=IP]`: the node installer's non-interactive mode (all defaults, no WireGuard interface created, HTTP on 0.0.0.0:9898).

## 2026-12-26 — move an interface to a node and back (2.6.0)

- New **Move to node** button on a local interface (Users page): the interface moves to a node with its private key, address, port and every peer (keys, addresses, limits, expiry and saved usage). Client configs stay the same: the server public key and the client endpoint do not change, so only the relay's port forward has to point to the node. Disabled peers stay disabled.
- **Move back to main server** (node scope) undoes it the same way. The latest node usage is saved first.
- Bots and scripts that create users with the old `iface_id` keep working: requests are redirected to the interface's new place. Reseller interface permissions follow the move.
- Node agent: new `POST /api/interfaces/import`. Update the node agent before moving.
- Fix: usage saved right before an interface goes down counted upload too in download-only mode.

## 2026-12-15 — traffic through GRE tunnels measured from the users' side (2.5.6)

- When users reach the server over GRE tunnels from a relay, the NIC carries every user byte twice, so download and upload looked equal. The dashboard now reads the GRE tunnels (download = tunnel TX, upload = tunnel RX). `WG_PANEL_NET_IFACE` still forces a single interface.

## 2026-12-15 — dashboard network rate counts the real NIC only (2.5.5)

- The dashboard's network speed and totals used `psutil.net_io_counters()`
  with no interface, which adds up every interface. On a relay/gateway server
  each user byte appears on the NIC, on the GRE/TUN interface and on the wg
  interface, so the shown rate was about 3x the real traffic. It now reads
  only the main NIC: the interface that carries the default route; if that
  cannot be found, the sum of non-virtual interfaces (wg*, tun*, gre*, lo,
  bridges and containers are skipped). Set `WG_PANEL_NET_IFACE=ens3` in `.env`
  to force a specific interface.

## 2026-11-27 — scripts/phantun-relay.sh

- New helper for relays (Iran -> foreign -> WireGuard server over GRE):
  carries WireGuard between the Iran relay and the foreign relay as fake TCP
  (phantun) when UDP / WireGuard inside GRE is throttled. Modes: `server`
  (foreign relay), `client` (Iran relay), `mss` (WireGuard server: TCP MSS
  clamp so client configs keep MTU 1420), `status`, `uninstall` (restores
  the plain UDP forward). Panel and client configs are unchanged.

## 2026-12-14 — config downloads keep the .conf name (2.5.4)

- Downloading a config from the peers page (local and node peers) and from
  the reseller panel was sent as text/plain, so Android browsers saved it as
  "name.conf.txt" and it had to be renamed by hand. Downloads are now sent as
  a file (application/octet-stream) and keep the ".conf" name. (The user
  page and the subscription page already did this.)

## 2026-12-12 — bot creates failing with "HTTP 0" (2.5.3)

- Seen on a live server: the wg0 interface lock was busy 100% of the time
  for over 10 s. Every create on wg0 waits for that lock, so the bot's
  request timed out ("HTTP 0") and web threads piled up behind it (TLS
  handshake timeouts in the log).
- Creating a user now waits at most 25 s for the interface lock and then
  answers `503 {"error": "iface_busy"}` (nothing created, safe to retry)
  instead of hanging.
- Every wait for, or hold of, an interface lock longer than 3 s is now
  logged with the panel function that holds it
  (`journalctl -u wg-panel | grep "alloc lock"`), to find what keeps the
  interface busy.

## 2026-12-02 — speed limit per month of the plan (2.5.2)

- The fair-use limit (e.g. 100 GB) now follows the plan length. Choose in the
  Speed limit window:
  - **Per month** (default): 100 GB per 30 days, counted from the start of the
    service and starting again every month (a 3-month plan gets 100 GB each
    month; a limited user is freed at the start of the next month).
  - **Whole plan**: limit × months of the plan (3 months = 300 GB, 6 months =
    600 GB) over the whole plan.
- Month-start usage is kept in `instance/fair_use_months.json`; when the limit
  is switched on, the current month counts from that moment.

## 2026-12-02 — download-only usage, renewal resets usage (2.5.0)

- **Usage counts only download** (traffic sent to the user, WireGuard
  "transfer tx" on the server); upload is not counted any more. Applies to
  data limits, the fair-use speed limit, the user page and "Top usage".
  Switching is seamless: usage so far is banked once at the first start of
  this version, then only download is added (nodes are switched as soon as
  they answer). `instance/usage_mode.json` `{"mode": "total"}` brings back
  download + upload.
- **Every renewal resets usage to zero**: when the duration is renewed (panel
  edit, bot, reseller renew) a new period starts, so data limits and the
  fair-use limit count per period, and a user blocked for data comes back.
  Top-ups (reseller "add") keep the usage. API: `"reset_usage": true/false`
  overrides, `"keep_usage": true` keeps it.
- **Reset usage now (one time)** in the Speed limit window: zero the usage of
  all users without a data limit (recommended), or of everybody. Runs in the
  background enforcer within ~15 s (`POST /api/usage/reset_all`).

## 2026-12-02 — fair-use speed limit (2.4.0)

- New **Speed limit** button on the peers page (next to Single-user): one
  switch for everybody. When on, every user whose usage passed the limit
  (adjustable: 100, 150, 200 GB…) is slowed down to the chosen speed
  (adjustable, Mbit/s) for download and upload. When off, nobody is limited.
- Checked every minute by the panel; a renewal that resets usage lifts the
  limit automatically. Limited users get an orange "Speed limited" tag.
- Done with `tc` police filters on the WireGuard interfaces (u32 hash on the
  address, cheap with hundreds of limited users). Works on nodes too through
  the node agent's new `POST /api/ratelimit` (update nodes from Update Center).

## 2026-12-02 — "Top usage" category on the peers page (2.3.2)

- New **Top usage** chip (and status option) on the peers page: all peers of
  the interface, ordered from the most used to the least used. Works with
  server-side paging, so page 1 holds the heaviest users.
- New sort option **Lowest usage**.
- Persian labels for the sort / status options that were still English.

## 2026-11-28 — dashboard users card (2.3.1)

- Users card: numbers no longer overflow their boxes (smaller font), the card
  is two rows: Online / Offline / Blocked, then **Active** / Total.
- New **Active** count: users that are enabled and not expired or blocked
  (online + idle).
- Health (App / Telegram) is narrower and stacked, so the users card gets the
  room.
- The Local / Nodes / Total switch of the users card stays inside the card
  (it ran past the edge, more with Persian labels); it moves to its own row
  when the title and switch do not fit side by side.

## 2026-11-20 — nodes get every feature (2.3.0)

Everything that worked only on the main server now works on nodes too.

- **Resellers on nodes**: node interfaces can be given to resellers (shown as
  "node name / wg0"). Agents create, renew, top up, enable / disable, change
  link, delete and bulk-delete node users exactly like local ones.
- **Fast paging on nodes**: the peers page pages, filters and sorts node
  lists on the server too (the node list is read at most every 8 s instead
  of on every refresh).
- **Expiry and data limits on nodes run in the background**: node usage and
  first use were only saved while someone had the node's peer list open, so
  data limits and first-use timers were not enforced otherwise. The
  enforcer now reads every node each cycle.
- **Renewed node users come back online**: a node user blocked for time or
  data stayed blocked after renewal; it is unblocked automatically now
  (same as local users). Single-user penalties on nodes also end on time.
- **Single-user (one device per config) on nodes**.
- **Users' traffic card includes node traffic**.
- **Change link on nodes**: new keys on the node, same address / usage.
- Node "Enable" no longer wipes usage and restarts the timer (the panel sends
  reset=false, same fix as local peers had).
- Node renewals reset usage from the node's real counter (before: from 0,
  which could count the whole counter as usage).
- Node peer create (legacy route): decimal GB (2.5) failed; stored as MiB.
- The global config domain applies to the main server only; agent users on a
  node copy that node's usual endpoint.
- Node agent: new cheap `GET /api/runtime` (one `wg show all dump` + interface
  counters, no pings). Update nodes from Update Center → nodes. Single-user
  and the traffic card need it; expiry / limits also work with older agents.
- README: how to install and connect a node.

## 2026-11-20 — second full check: subscriptions, traffic control, nodes, bot (2.2.8)

Reviewed the remaining parts: multi-location subscriptions (admin and
public page), traffic control (domain / IP / country blocking), the node
agent, the Telegram bot menus and the user-page templates.

- Telegram bot: numbers typed on a Persian keyboard (۱۰، ۲٫۵) in any bot
  prompt (days, GB, counts…) are read as 10, 2.5.
- Telegram bot: /admins failed when an admin note contained "<" or "&"
  (Telegram rejected the message); names and notes are escaped now.
- Removed `install-gui.sh` and the `installer/` folder: an old leftover whose
  program file was missing, so it could never start (and it would have run
  an unauthenticated root web page on port 8888). Use install.sh.
- Checked and fine: traffic-control rules only accept validated IPs /
  networks / country codes (nothing user-typed reaches nftables), the public
  subscription page escapes every name, the node agent requires its API key
  on every route.

## 2026-11-20 — full source check (2.2.7)

Whole source checked with static analysis (ruff for Python, eslint for the
browser scripts, shell syntax) plus a manual review of security-relevant code.

- Security: without `FLASK_SECRET_KEY` in the environment the panel used the
  public default "change-me" to sign login cookies (anyone could forge an
  admin session). A random key is now generated once and kept in
  `instance/secret_key` (installs made with install.sh already set a key).
- Security: login page messages are no longer rendered as raw HTML.
- Security: Telegram admin usernames / notes are escaped on the Settings and
  Telegram pages.
- Backup restore: the "file stays inside the target folder" check used a
  plain text prefix (/etc/wireguard2 passed for /etc/wireguard); it compares
  real paths now.
- `wgpanel` CLI (agent/node.py): "downgrade release" and its rollback crashed
  because `tempfile` was not imported.
- install.sh always installs the latest version from GitHub (main branch),
  both on a fresh server and when run again on an existing install.

## 2026-11-20 — bot token never shown (2.2.6)

- Backup → Telegram: when the connection to Telegram failed, the error text
  (shown on the Backup page and stored in the backup status) contained the
  full request URL with the bot token. The token is masked now.
- Persian UI: user names are never translated. A user (or reseller) whose
  name matched an English UI word (e.g. "Pro", "Free", "Admin") was shown
  with the Persian word instead of its real name.
- Telegram bot: the bot token is also masked in the bot's admin log details.
- Telegram bot: the backup-restore file handler now checks admin access
  itself (before, it relied only on the restore state set from the admin
  menu, so a removed admin with an open restore could still upload).

## 2026-11-20 — Persian digits in number prompts (2.2.5)

- "Delete expired" (days) and "Subnet prefix" accepted only English digits;
  numbers typed on a Persian keyboard (۳، ۲۰) were rejected. Converted now.
- Agent create form: decimal GB (e.g. 2.5) was blocked by the browser; the
  box accepts 0.1 GB steps now. Renew suggests the user's current volume
  with one decimal (tests under 1 GB suggest the default instead of 0).
- Agent list: after deleting the last users of the last page the list said
  "no users"; it now shows the new last page.
- Removed a duplicate `?v=` from the agent / resellers asset links (the panel
  already adds a version to every static file).

## 2026-11-20 — agent API fixes (2.2.4)

- Agent create: parallel requests (e.g. a bot sending many at once) could
  all pass the daily test quota and the max-users limit together. Creates of
  one agent now run one at a time (file lock, works across workers).
- install.sh on an existing git install: the remote is set to this
  repository first, so an older install that still points at another
  repository is not reset to that one.
- Agent users list: one database query per user was made to find its
  interface; interfaces are read once now (faster for agents with many
  users).

## 2026-11-20 — resellers page fixes (2.2.3)

- Security: a new reseller could be opened with the login cookie of a
  deleted reseller (SQLite reuses the deleted id and both started at session
  version 1). New resellers start at a random session version.
- Deleting a reseller also deletes its wallet ledger, so a new reseller that
  gets the same id does not inherit old transactions, test quota or spending.
- Charge: amounts typed with Persian digits (۵۰۰۰۰۰) or Persian separators
  were rejected; they are converted now.
- "Users on/off" no longer asks you to type "on" / "off": two plain
  confirmations (disable all, or re-enable).
- "Users on/off": when a few users failed, the result showed only as an
  error; it shows "done / failed" now.

## 2026-11-20 — agent panel fixes (2.2.2)

- Agent dialogs: an empty number box showed in confirm dialogs (delete,
  rotate…). Elements with the `hidden` attribute were shown when their class
  set `display`; this also showed empty result boxes. Fixed in the agent and
  resellers pages.
- Agent dialogs: closing a dialog with Back (phone) or Escape could run the
  action, because the reused dialog kept the "ok" answer of the previous one.
- Agent dialogs: Enter in the GB box pressed Cancel; it presses OK now.
  Decimal GB (e.g. 2.5) is accepted in renew / add dialogs.
- Agent list: changing the status filter or search clears the selection, so
  "delete selected" never deletes users that are no longer on screen.

## 2026-11-19 — bug fixes (2.2.1)

- Agent refund: deleting an unused agent user could refund more than was
  paid. SQLite reuses the id of a deleted last user, so payments of an older,
  already deleted user with the same id were counted too. Only payments made
  after the user was created count now.
- Agent renewal: if a renewal failed, the money came back but the user's
  usage had already been reset to zero. The usage is restored now.
- Agent volume users: a tiny volume (e.g. 0.0001 GB) rounded the cost to 0
  and made free accounts. Volume is in 0.1 GB steps, 0.1 GB minimum.
- Peers page: opening a peer from Diagnosis (edit link) said "peer is not in
  this interface" when the peer was on another page of the list; it is now
  loaded by id and the editor opens.

## 2026-11-18 — users' traffic on the dashboard

- New "Users' traffic" card on the dashboard: today, yesterday, last 7 days,
  this month, last month and all time (download / upload), plus a 30-day bar
  strip. Days follow the panel timezone.
- A background thread samples the byte counters of every WireGuard interface
  once a minute (`instance/traffic_stats.json`, ~13 months kept); interface
  restarts and reboots are handled. Counting starts when this version runs.
- API: `GET /api/traffic_stats`.
- Language button moved into the sidebar; sidebar bottom controls sit right
  under the menu.

## 2026-11-18 — peers page: server-side paging

- Local interfaces: search, status filter, sort and paging now run on the
  server (`GET /api/peers/page?iface_id=&page=&per=&q=&status=&sort=`). The
  browser receives only the visible page (8–50 peers) plus summary counts and
  the ids of all matching peers (for "Select all in this filter"), instead of
  every peer of the interface (≈4 MB for 2700 peers) on each refresh.
- The server builds the full list at most every ~8 s (or right after a change)
  and slices pages from it, so many open tabs do not multiply the work.
- Node scopes keep the previous full-list behaviour.

## 2026-11-18 — faster peers page on big interfaces

- Measured on the live server: the full peer list of wg0 (2737 peers) is
  3.8 MB and takes 1.3 s to build; the page downloaded and re-processed it
  every 5 seconds, and again after every click.
- Now, on interfaces with 400+ peers, the 5-second auto refresh asks only for
  the peers visible on screen (`/api/peers?ids=…`, a few KB) and the full list
  is reloaded once a minute or on an explicit refresh / interface change.
- Enable / disable / reset on one peer reloads just that peer.
- New read-only `scripts/speed_diag.py`.

## 2026-11-18 — safer peer card buttons

- Every action icon on a peer card now shows its name under it.
- **Enable** no longer wipes the peer: it used to reset used traffic, first
  use and the timer (time started again from the next connection). It now only
  re-enables (`reset:false`) and keeps usage and expiry.
- Enable, Disable, Reset data and Reset timer now ask for confirmation and say
  exactly what they do.

## 2026-11-18 — reseller GB price and agent API

- Resellers: new **Price per GB** (0 = monthly unlimited, as before) and
  optional **Extra month for GB users**. Volume user: GB × price/GB covers the
  first month, each further month costs the extra-month price (0 = free).
  Unlimited user: months × price/month. If price/month is 0 and price/GB is
  set, a GB amount is required. Same rules on renew (renew can set new GB).
- Agent API: each agent gets an API key (admin: Resellers → API, or the agent
  itself: API tab in /agent). Header `X-Agent-Key: rsk_…` on `/api/agent/*`
  lets the agent's own bot create / renew / disable / delete its users and
  read links and configs, paid from the same wallet. New: `GET
  /api/agent/peer/<id>`, `GET /api/agent/peer/by-name/<name>`.
- The admin login page also accepts reseller credentials and opens /agent;
  admin "Login as" opens a reseller's panel.

## 2026-11-18 — Persian (فارسی) language

- New **فارسی / English** button in the top bar (and the mobile top bar).
  The choice is saved per browser. With Persian, every admin page, dialog,
  toast and confirmation is shown in Persian (about 3,300 UI strings in
  `static/js/i18n-fa.js`, loaded only when Persian is chosen). User data —
  peer names, IPs, notes — is never changed. Layout stays left-to-right.
- Also on the login and first-setup pages. Customer link pages are unchanged.

## 2026-11-18 — update reload fix, sidebar handle

- After an update the page reloaded before the panel had actually restarted
  (the updater reports "completed" first and restarts a second later), so it
  showed an error and needed several manual refreshes. The page now waits
  until `/api/healthz` answers from the new panel process (new `boot` id) and
  then reloads once. Takes effect from the update *after* this one.
- Round button on the sidebar edge to expand / collapse it (desktop/tablet).
- Resellers page fits phone screens.

## 2026-11-18 — 2.2.0: reseller (agent) panel

- New **Resellers** page in the sidebar. For each agent you set: username and
  password, price per month (Toman), max users, allowed interfaces, free test
  accounts per 24h (length and MB), whether they may put a GB cap on users,
  and enabled/disabled. **Charge** adds money to the agent's wallet (a minus
  amount deducts). Every wallet movement is in the agent's **ledger**.
- Agents log in at **`/agent`** (own login page, Persian UI). They can only:
  create users (only on their allowed interfaces, only with enough balance —
  the price is taken from the wallet), create free test accounts, renew
  (remaining time is kept, traffic restarts from zero), disable / re-enable
  users they disabled themselves, delete users, copy the user link and
  download the config. Deleting a user that was never used within 48 h of
  creation refunds its cost.
- Agents are never logged in as the admin: every admin page and API stays
  closed to them, and they only ever see their own users.
- The admin sees the agent's users (Resellers → Users) and a reseller tag on
  each of those users on the Peers page, and can disable / re-enable all users
  of an agent at once. Deleting an agent keeps its users (they become yours).
- Fixed a crash in automatic backup error logging and a dead check for nodes
  without a public key.

## 2026-11-18 — delete expired peers per interface

- New **Delete expired** button next to Subnet/Delete on each local interface.
  It asks "expired at least N days ago" (0 = all), shows how many peers match,
  and deletes them in one batch after confirmation. A database copy is saved
  first in `instance/safety_copies/` (newest 3 kept).
- Peers in a subscription and first-use peers that never connected are never
  touched. API: `POST /api/iface/<id>/delete_expired` `{"dry_run": true, "older_than_days": 0}`.

## 2026-11-11 — enforcement & stability audit

Tested end-to-end with a stateful fake `wg`/`ip`, real SQLite and 2000 peers.

- **Fractional data limits**: 0.5 GB was stored as 0 and the peer became
  *unlimited*; 10.5 GB became 10. Fractional GiB are now stored in MiB
  (create, bulk create and edit).
- **Admin-disabled peers** (`offline`) are no longer converted to `blocked`
  by the enforcer, so renewing them does not silently re-enable them.
- `POST /api/peer/<id>/enable` accepts `{"reset": false}` to re-enable
  without resetting used traffic and expiry (the panel UI keeps the old reset).
- `/api/peer/<id>/shortlink` always returned 404 (shadowed by the
  public-key route); fixed.
- Cross-process lock around every `.conf` rewrite: workers and the enforcer
  could overwrite each other's changes.
- Mass expiry is much faster: conf edits no longer scan the whole file in
  Python per peer, and the `wg show all dump` cache is kept when peers are removed.
- Re-enabled peers restart their traffic offset at 0.
- **Deleting a peer left a blackhole route on its IP**, so the next customer
  who got that IP had no internet. Delete now removes it, and interface
  startup removes stale blackholes left by older versions.
- Updater records the installed commit from the downloaded archive itself,
  so "update available" keeps working when the GitHub API is rate-limited.

## 2026-11 — first release

- Renamed to **WireGuard Dashboard**.

## Speed / stability
- Expiry & data-limit enforcement runs in one background enforcer (not inside HTTP requests).
- One `wg show all dump` per cycle instead of several `wg` calls per peer.
- SQLite WAL + busy_timeout; consistent DB snapshots for backups.
- gunicorn `gthread` workers; 30 s inactivity timeout on every client connection
  (stalled scanners can no longer freeze the panel). `WG_CONN_TIMEOUT` to change it.
- `/api/peers`: one query for all short links, cached timezone/endpoint lookups,
  4 s shared response cache (cleared on any write), gzip, slow-call logging.
- Static assets versioned and cached; settings file cached.

## Enforcement accuracy
- A failed/timed-out traffic read no longer double-counts usage.
- Blocked/disabled peers are removed from the `.conf` file too (do not return after restart).
- Editing a blocked peer does not reconnect it; renewing (more days/data) unblocks automatically.
- Failed disables are retried instead of being marked blocked while still connected.

## Features
- Interface subnet resize (e.g. `/24` → `/20`) with NAT rule rewrite; `/20` default for new interfaces.
- **Change link**: new keys + new user link, old config and link stop working; name, data, usage and expiry kept.
  API: `POST /api/peer/<id>/rotate`.
- Bulk delete with "select all in this filter". API: `POST /api/peers/bulk_delete` `{"ids": [...]}`.
- Single-peer lookup: `GET /api/peers?name=<name>` or `?id=<id>`.
- Responsive layout fixes for tablets / "desktop site" mode on phones (`static/css/responsive-fix.css`).

## Bug-hunt round (Nov 11)
- **Interface could be wiped under load**: the "is the interface up?" check ran a full `wg show <dev>` with a 1.5s timeout. On a busy server it timed out, the panel thought the interface was down and, while creating a peer, ran `ip link del` on the live interface (every user on it disconnected). Now uses a tiny `wg show <dev> public-key`, a slow answer counts as up, and an existing link is never deleted automatically.
- Runtime key checks (`allowed-ips`) timeout raised from 2s to 10s (a timeout made blocked peers stay in the kernel, or a delete be reported as done when it was not).
- Traffic is saved right before an interface goes down (resize / down / delete); before, the traffic since the last sample was lost.
- Dashboard peer counters: Total fixed (was always 0), uses the shared WireGuard snapshot, Offline tooltip shows idle vs disabled.
- Users page opens faster with thousands of peers.
- Unlimited-volume users (data limit 0, sold by the bot as time-only plans) now show how much they used ("X used · No cap") on the users page and on the customer page; before they showed "0 MiB left · 0 limit" or "No data allowance".
- Usage meter no longer flips from "remaining %" to "used %" after the first refresh; logs popup "Total usage" was doubled.
- **Usage inflation fixed**: web pages and the bot read usage from a 1-2s old WireGuard snapshot; when the enforcer had already saved a newer offset, the old value looked like a counter reset and the WHOLE counter was added again on every request (users showed hundreds of GB or TB). Usage is now written only by the enforcer (fresh snapshot each cycle) and by explicit actions; all other reads are read-only.
- Renewal of a peer that never really left the kernel no longer counts its whole counter again; reset-usage and enable read a fresh counter instead of a 2s old snapshot.
- **Renewals fixed**: an expired customer renewed with the same plan length stayed blocked ("no change"); first-use services were renewed from their first connection instead of from now (10 days left + 30 bought = 20). Edit API accepts "renew": true; the bot sends it.
- First use after a timer reset waits for a new connection (an old handshake from days ago used to start the timer immediately and the customer lost those days).
- Regular (not first-use) services no longer restart their timer at the first connection (a service created 3 days before the customer connected got 3 free days).
- Saving the edit form without touching the duration no longer restarts the timer of bot-renewed customers (the form drops minutes; renaming a customer 20 days into a renewal gave 20 free days).
- Update Center shows the installed commit next to the version (v2.1.0 · abcd1234) so it can be compared with the latest commit; VERSION bumped to 2.1.0.
- Resizing an interface while the bot creates users: creation waits for the resize, and the post-resize reconcile can no longer remove a user created in the same instant (it was dropped from WireGuard until the next restart); one creation used to fail with HTTP 500.
- Auto-backup can run every hour, or every 2, 3, 6 or 12 hours (minute of the run time, counted from its hour).
- **Automatic network tuning** (at start and every 10 minutes; GET/POST /api/network_tuning, env WG_NET_TUNING=0 to disable): RPS on single-queue NICs (VPS virtio_net sent all receive work to one core), rx-udp-gro-forwarding, and NOTRACK for the WireGuard UDP ports when the INPUT firewall is not strict. Only default values are changed; rules are tagged "wg-panel-notrack" and removed when turned off.
- Dashboard CPU chart no longer drops to 0 (or jumps to 100): psutil keeps the previous sample per THREAD, and requests are served by different threads and workers, so a fresh thread compared two readings taken microseconds apart. CPU is now computed from /proc/stat with one sample shared by all workers.
- **Security (CSRF)**: /api/ writes authenticated by the login cookie must now come from the panel itself (Sec-Fetch-Site, Origin fallback). A page on another subdomain of the same site could otherwise make the admin browser disable, delete or rotate peers. API-key callers (the bot) are unaffected.
- **Security (XSS)**: user names, phone numbers, Telegram IDs and event details were inserted into the users page as HTML; a name containing code ran in the admin browser (page load, edit, logs, more info, confirm dialogs). All are escaped now. Browser test covers every page and window that shows them.
- Users page and dashboard now use the same "online" rule (connected within the last 3 minutes); the users page used 45 seconds, so connected users flickered and the two counts never matched.
- Block, unblock, enable, edit and change-link take the same per-interface lock, so they cannot interleave with a reconcile or resize of that interface.
- Restoring a database backup now restarts the panel automatically (the background enforcer and other workers kept using the old database file until a manual restart).
- Reset timer no longer turns an admin-disabled service back on.
- Update Center keeps only the newest 10 code backups (they were never deleted).
- Database indexes added at startup (peer events, public key, name, status, admin log): peer deletes and log views no longer scan the whole event table.

## Single-user enforcement (one device per config)
- WireGuard cannot limit devices, but one key has only ONE endpoint at a time: when the same config is connected on two devices at once, its endpoint keeps switching between them. The panel reads `wg show all endpoints` every 5s and counts switches BACK to an endpoint already seen in the last 5 minutes. Roaming (Wi-Fi <-> mobile) and NAT port changes move to new endpoints and do not trigger it.
- Action (configurable from the **Single-user** button on the Peers page): disconnect the config for 10, 30, 120, 720 minutes on the 1st, 2nd, 3rd, 4th+ offense (forgotten after 24h without a new one), or only mark it. Exempt list by name or id.
- Users page: red "Multi-device · Nm" badge while disconnected, amber "Multi-device xN" for 24h, filter "Multi-device (24h)", click the badge to forgive and reconnect. Enable also lifts a penalty.
- Customer page shows "Paused" and a Persian/English notice with the minutes left.
- Traffic is saved before the disconnect; after the pause the peer reconnects automatically (unless it expired meanwhile). API: `GET/POST /api/single_user`, `POST /api/peer/<id>/clear_multi_device`, peer fields `shared_strikes`, `shared_last_at`, `shared_block_until`.
