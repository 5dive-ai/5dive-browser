# 5dive browser — changelog

One plugin, one repo, one changelog. Entries before 2026-09-20 were carried over from
`5dive-ai/5dive-plugins/CHANGES.md`, which browser shared with telegram, dashboard, buzz and
voice — every two PRs to that file collided trivially, and splitting it is the reason this repo
exists (DIVE-4661). Only the sections that named a `browser <version>` came across; the rest of
that file stays where it is.

## Unreleased

### Fixed: run helpers in isolated mode (DIVE-12320), 1.121.3
- The python helpers start in python's isolated mode, so they behave the same from any folder. Nothing changes in what the commands do.

### Fixed: a signed-out SMMplanner or X no longer reads "authenticated" (DIVE-12265), 1.121.2
Box report 5285.
- The login check in an open browser looked once, 0.8 s after the page loaded. SMMplanner draws its sign-in
  form 0.9-8 s after that and X 2-4 s, so a dead login read as alive and the next command was refused.
- On those two sites the check now keeps looking for the sign-in form, and answers as soon as it is there. A page
  that never finishes drawing is UNKNOWN, never "authenticated". SMMplanner's live login answers as soon as the
  app knows its user; a live X login's check in an open browser now takes 8 s, until a signed-in marker is measured.
- Every other site keeps its single quick look. Measured signed out: reddit.com, github.com and google.com have
  their sign-in in the page from the start, tilda.cc redirects on the server, the rest are not read this way.
- When an open browser reads "logged out", the login's audit file now gets the names of the cookies it had (never a
  value) and any 401/403 the site itself answered, so a login the site ended can be told from a lost cookie.
- Harness: the late sign-in form harness, with 1.121.1 as the control (N1).

### Fixed: a signed-in Telegram login no longer reads "logged out" after a page of an empty second account (DIVE-12205), 1.121.1
- An agent opened `web.telegram.org/k/?account=2` in a profile with one account and got the QR page of the empty
  second slot. That tab was then the login check's answer for the whole profile: every later command was refused
  and the owner was asked to sign in again, with the login alive all along.
- On a one-tab site, a sign-in form on any other address than the check's own is now judged again on that address,
  in the same tab, before it counts. The tab is never moved while a person is using the window; an empty slot
  then reads UNKNOWN, not logged out.
- A page of an empty slot says so: that slot has no login here, open the address without `account=`.
- Harness: `browser_single_tab_unit.sh` S8-S10, E3-E6, with 1.121.0 as the control (N2).

### Fixed: photos and videos upload with their real type, big videos upload, and input mode reaches shared logins (DIVE-11998), 1.121.0
Box report 5057.
- **The type.** An `upload` step took the file's type from the `file` command alone, and a box without that
  package sent every photo and video as `application/octet-stream`. It is now read from the file's first
  bytes, then `file`, then the name. A `"mimeType"` on the step is used as given; one that is no type is refused.
- **The size.** A file up to 1 GB uploads (it was 16 MB). Over 16 MB it goes to a served browser as plain
  bytes on its own connection (`session-daemon put`, `lib/uploads.cjs`), onto disk and never into memory. It is
  still opened only by the seat that asked: the browser gets bytes and a random id, never a path. Refused when it
  would leave under 1 GB of disk free. A browser served before this version says to restart it.
- **The first act on a cold browser.** An act could find the tab already on its url while the page was still
  arriving, and its next step ran on an empty page. It now waits for the page (10 s at most). It was in the
  `routine-bench` reds on live Wikipedia.
- **The setting.** After `config drive=input` an agent on the box's login stayed in the automated browser, so its
  `wait` and `move` were refused: it read a marker only a serve rewrote. `config` now updates it, and the
  agent's next command switches.
- **One site alone:** `sudo 5dive browser config drive=input|cdp|auto --site=<site>`, over the site's adapter and
  the box default. `config` lists them. An input-mode step on an automated site names this command.
- Harness: `browser_act_upload_unit.sh` T, B, D, L2-L4 (its live arms never ran in CI: it sat before the
  playwright-core install), `browser_group_window_unit.sh` W; both hold the old tree as the control.

### Docs: five lessons from real browser jobs (DIVE-11976), 1.120.2
- `use-browser/references/lessons.md`: an email counts as sent only when it is in Sent, read the To
  address back before Send, a reply in an old thread can leave from another address, a daily limit
  means stop until tomorrow, count the results a search really shows. Words only; no verb changed.

### Fixed: the approved re-run is accepted when the page is still open (DIVE-11742), 1.120.1
- `act <url>` stopped for the owner, the owner said yes, and the same act with `--approved=<id>` was
  refused as "different steps" whenever the browser was still on that page. It now runs, once.
- The yes still covers only what was asked: another value, step or page is refused.
- The approved run starts where the asked one started: a page the act opened itself is opened fresh, so
  nothing is typed twice; a page that was already open is not reloaded.
- Uploading a document or signature saved in the Vault works: every such upload was refused before it
  started ("missing 'path'"), and an approved `act <url>` would have sent an empty file.
- Harness: `browser_plugin_unit.sh` T50j-T50q (one mutant), `browser_saved_fill_unit.sh` V10.

### Fixed: the owner's answer in the app reaches the agent, and the list shows only what waits (DIVE-11554), 1.120.0
- Approve or Decline in the 5dive app now tells the asking agent at once, as a tap on Telegram does. One
  message per answer, however often the button is pressed.
- `approvals`, and so the app's "Waiting for you", lists only asks that still wait: not one already
  approved, and not one older than 30 minutes.
- An ask that stopped only because the agent had just read a page carries that reason (`because`), so the
  owner can be told why and which setting ends it. An ask the owner's own setting makes carries none.
- Harness: `browser_asks_waiting_unit.sh`, with three mutants.

### Fixed: the owner's stop reads the same element the click uses (DIVE-11480), 1.119.1
- Before a click or a key press that pays, posts, sends or deletes, the element is taken from the page
  once: the owner's check reads that one, right before the step acts, and the step acts on that one.
- If the page replaces the element in between, the new one is read before anything is clicked.
- An element the page will not let us read is not clicked: the step fails and says to take a new snapshot
  and use its ref.
- A click is also read where it lands: the button around an icon, or the control inside a box or a frame.
- The ask for a send shows the text typed in the message box the owner can see, never a hidden field.

### Fixed: the owner is asked on pages in more languages too (DIVE-11411), 1.119.0
- Pay, publish, send and delete buttons were known by their English words only, so on a page in
  another language a message was sent right after a page read with nobody asked. The buttons are now
  read in more languages (`browser/lib/risk-words.cjs` is the list; a language not in it is not covered).
- A button whose label names the send shortcut (Ctrl/Cmd+Enter) is a send in any language, and so is
  that shortcut pressed under its other names (the keypad's Enter, left and right Ctrl).
- `"kind":"pay|publish|send|delete"` on a step now counts on every site, not only in input mode. It can
  only raise: a step is never less than what its label says. Any other `kind` is refused.
- Where the page's language is not in the list, the button that submits a written message asks as a send.
- The amount on a pay ask is read off the total line in more languages.
- Harness: `browser_more_languages_unit.sh`, with the old classifier as the control.

### Fixed: Booking.com for hotel owners, and a sign-in nobody made (DIVE-11309), 1.118.6
- Asked to connect Booking.com for guest messages, an agent opened the traveller home page. Booking.com has
  two logins, so `connect-request booking.com` now sends nothing and names both: `admin.booking.com` opens
  "Sign in to manage your property" straight away, and `--main-login` asks for the traveller account.
- Booking.com read as signed in when nobody had signed in: the page was looked at before its sign-in link
  was added, or it was a robot check. It now reads signed in only when the page is drawn and has no sign-in
  button; anything else is not connected. A traveller login never reads as the hotel's.
- Harness: `browser_two_logins_unit.sh`, with the old adapter as the control.

### Fixed: the owner's approval settings have one place (DIVE-11276), 1.118.5
- An installed copy reads the approval policy, the sign-in gates and the approvals from their fixed
  place. The test settings work only in a checkout.

### Changed: six more lessons from real browser jobs in the skills (DIVE-11156), 1.118.4
- `use-browser` lessons: a sign-up refused on security grounds is a stop, a work account's admin
  block is not a robot check, read the task again right before you post, the owner's yes is not a
  moderator's yes, hidden words were not read, reload before you delete twice. `connect-site`: a
  sign-in ask runs out, so read the expiry it prints. Words only; no verb changed.

### Fixed: the picture on a check or take-over ask opens in the app (DIVE-11100), 1.118.3
- The snapshot was written under the agent's private `~/.cache/5dive-browser` folder, which the
  server's file reader cannot open, so the app's read of the picture failed. It is now written to
  `~/.5dive-browser-asks` in the agent's home, readable like any attachment even where `~/.cache`
  itself is private; day-old pictures in the old folders are dropped. Harness:
  `browser_connect_app_unit.sh` arms N1 and N1b.

### Fixed: another agent's live browser is never taken for a dead one (DIVE-11063), 1.118.2
- On a server that hides other users' processes, a profile lock or a lease held by another agent
  was read as abandoned: its process is invisible, not gone. The check now asks the system whether
  the process exists (it answers "not yours" for a live one), so the lock and the lease stay put.

### Fixed: the app chat is reached with the server's own key for 5dive's API (DIVE-11001), 1.118.1
- A login, check or take-over ask posted to the owner's 5dive app chat now reads the server's key
  for 5dive's API from `/etc/5dive/box-api.env` (next to `connectord.env`) when that file is
  there, and the `connectord.env` key only while it is not (a server that has not updated yet).
  The local viewer bind is unchanged. Harness: `browser_connect_app_unit.sh` arm A2k.

### Added: the app chat's «Needs you» card gets a picture and may open inside the app (DIVE-10907), 1.118.0
- A check or take-over ask in the 5dive app chat now carries a snapshot of the stuck page
  (`metadata.snapshot`: a PNG of the served browser's display, written as the asking seat under
  `~/.cache/5dive-browser/asks/`, pictures older than a day dropped) and, on a 5dive server whose
  web address lets the app frame it, `link.embed: true`. The app draws the ask as one card and
  opens the box's viewer in its own full-screen sheet; older apps ignore both.
- Best effort: no served display or no node is an ask without a picture, never a failed ask. A
  login ask (Connect) is unchanged. New `lib/ask-snapshot.cjs` (x11.cjs's GetImage, nothing to
  install). Harness: `browser_connect_app_unit.sh` arms N1-N3.

### Fixed: single-tab sites like Telegram Web stay on one tab across probes and verbs (DIVE-10842), 1.117.3
- Every warm `act`, `snapshot`, `read`, `shot`, `tree`, `status` and scheduled `probe-all` ran
  `probeRequest` in a fresh tab (`ctx.newPage()`) while the working tab was already open on
  `web.telegram.org`. Opening that second tab tripped Telegram Web's origin-wide tab lock,
  kicking the working tab into `[Inactive] Many sessions. So conflict... Reload App`, and the next
  verb's `stay` check reused that inactive tab without reloading it.
- Adapters can now set `probe.single_tab: true` (and optional `probe.conflict_when_dom_matches`).
  `web.telegram.org.json` enables both.
- In `session-daemon`, single-tab requests reuse any existing tab on that site (including an
  in-flight `startUrl` navigation on tab 0) across `probe`, `plan`, `snapshot`, `tree`, `read`,
  and `render`; close stray duplicate non-opener tabs on that host; await scratch-tab teardown
  before returning when no tab existed yet; and reload once if a kept tab is already stuck on
  its conflict screen (never while a person is in the viewer or holds a handoff).

### Fixed: Telegram login view and probe use Web A (`/a/`) instead of Web K (`/k/`) (DIVE-10850), 1.117.2
- On a fresh profile, Telegram Web K (`/k/`) stalled in the login view (`serve --login`): the QR
  code never rotated (>3 min) and the phone-number form had an empty Country field because K's API
  handshake (`getNearestDc`) never completed, while Web A (`/a/`) in the same Chrome rotated its QR
  normally (3 hashes in 34 s).
- `browser/adapters/web.telegram.org.json` now opens `https://web.telegram.org/a/` for `serve
  --login`, `auth`, `status`/`probe-all`, and default site verbs (for both `web.telegram.org` and
  suffixed profiles `web.telegram.org_<label>`), recognizes Web A's signed-in `chat-list` alongside
  Web K's `chatlist` (`class="([^"]* )?(chatlist|chat-list)[ "]`), and adds Web A's phone sign-in
  form (`auth-phone-number-form`) to the logged-out marker. Existing profiles signed in on K stay
  signed in on A because both clients share origin `localStorage` session slots (`account1` and
  `user_auth`).

### Fixed: a saved document or login on the page the browser already holds (DIVE-10780), 1.117.1
- QA walk 12-16 (DIVE-10699's re-walk): an upload of a Vault document to the page the agent had
  just opened failed five ways, all exit 64. `act <url>` for the page the served browser holds
  drops the URL (DIVE-6247), and the saved-value hop through root then refused for a missing
  start page ("names the page it starts on"), while the first rule said "give act no URL".
- The start is now the page that browser was left on (the same crumb the first rule reads), for
  that profile only and within its 15 minutes. A login's host is still checked by the driver on
  the page at the moment it types, so the crumb only decides where the act starts.
- The use-browser skill's trigger line names Vault documents, so "upload my Vault document <name>"
  reaches `doc-read` and the `"saved":"<name>.doc"` upload instead of a search of the box's folders.

### Added: documents in the Vault, used only after the owner's yes (DIVE-10699), 1.117.0
- lodar 12-15: «can we also add documents to vault? like company papers / ids / contracts?». A
  document the owner saved on the box (`5dive secret link --save=<name> --document`, encrypted at
  rest) now reaches a form two ways, each asked apart so the owner knows which: an act upload step
  `"saved":"<name>.doc"` hands the file to the site as it is, and `5dive browser doc-read <name>
  --why=…` puts its text (a PDF) or a picture (a photo, reaped after 15 minutes) in front of the
  agent.
- Both ask the owner **every** time, a new kind `document` that no policy and no preset allows,
  naming the document and where it goes. Before the yes, root hands the seat an empty stand-in, so
  the file never leaves root for an ask; the yes is bound to the steps (an upload) or to the name
  and the reason (a read), and spent once.

### Fixed: a signature upload asks the owner, and an approved sign-pdf reaches root (DIVE-10699)
- Both step loops rebuilt each step from a fixed list of fields and dropped `sign`, so an upload of
  the saved signature (DIVE-10570) never read as `sign` and never asked. `sign` and `document` now
  ride on.
- `sign-pdf` was not in the bin's list of verbs kept as root, so on a real box its approved run was
  dropped to the seat, re-ran itself through sudo and was dropped again. `sign-pdf` and `doc-read`
  are kept as root now; each drops to the seat itself.

### Fixed: a page behind a hidden cookie banner is waited for, not read as empty (DIVE-10704), 1.116.2
- Box report 3593: a read that started the browser came back with no words and exit 0. The
  archive's app had not drawn yet, and its body held only a cookie banner that was still hidden.
  Its hidden links counted as page content, so the browser did not look again and did not say
  NOT READY. The same page without the banner was flagged (report 3016).
- Blank is now judged by what a person would see. Hidden elements do not count, and the served
  browser asks the live page itself, which also sees what a stylesheet hides. A page that draws
  is read with its text; one that stays blank is NOT READY (exit 76, `loading_screen: "empty"`).
  A visible form with no words is still the page.

### Fixed: a box that cannot show a browser no longer sends the owner a Connect button (DIVE-10708), 1.116.1
- An agent on a box with no browser viewer (no x11vnc, no websockify) ran `connect-request`, was
  told "asked the owner", and the owner's tap was the first thing to fail ("this box cannot hand
  out a browser viewer"). It happened to lodar on 2026-12-15, asked from poke-two.
- The ask now checks Xvfb, x11vnc and websockify before a code is minted or a message sent, and
  refuses with exit 69, naming what is missing. The owner-shell ask (no Telegram) is unchanged.
- Check: the connect-request unit harness, arms V1-V5.

### Fixed: after the owner logs in through an agent's Connect and taps Done, that agent uses the login (DIVE-10669), 1.116.0
- An agent with its own old, signed-out copy of a site kept using that copy after the owner
  logged in to the site for the whole box through the agent's Connect: Done said
  "authenticated", the agent still read "expired", and every new Connect repeated it (box
  report 3552).
- Done now removes the asking agent's own copy when it is signed out (seen expired, or never
  seen signed in), so the agent uses the owner's new login at once, and tells the agent so. A
  copy that may still be signed in is kept, and the agent is told how to drop it
  (`5dive browser forget <site>`).
- `ls`, and the "is logged out" refusal, now say when a seat's own copy hides a login the box
  has, and name the same way out.

### Fixed: the agent can sign in with the login your Vault holds, instead of being told to and then refused (DIVE-10660), 1.115.1
- Box report 3542: `connect-request google.com` said the Vault holds a login, sign in with it
  (snapshot the form, then act with the saved fields), and both commands then refused with
  "google.com is logged out … A person clears this". On a site with an adapter the login check
  reads logged out exactly when the agent needs to sign in, so the owner was asked anyway.
- While the Vault holds a login for the site, a logged-out site now lets two things through:
  `snapshot` of its sign-in page (its probe page, a URL whose path reads as a sign-in, or Google's
  accounts pages; a host or a query that names a sign-in does not count) and an
  `act` that types a saved field of that login. Each says so on stderr, with `--saved-failed` as
  the way back to the owner. `shot`, `read`, `links`, `tree`, `run` and any act without a saved
  field still refuse, as does everything when the Vault holds no login for the site.
- Google's own email and password pages, which always stopped the agent, are now allowed for that
  same sign-in only, and only a Vault value is typed on them. A wrong password or an unknown
  account stops and sends the agent to its owner with `--saved-failed`; a sign-up, a wider
  consent and every other Google stop are unchanged.
- Tests: a new saved-signin harness (its own CI step) and G20/G21 in the Google classifier
  harness, each with a mutant; the saved-signin harness also runs main before this fix as a
  negative control.

### Fixed: a captcha in the middle of a form is handed to the owner in the same window, form and all (DIVE-10654), 1.115.0
- An agent filling a sign-up in the automated browser (the default) that met a captcha could
  not show its owner that page: `handoff` refused anything not in input mode, and the
  `connect-request` it named restarted the browser, so the owner got the site's homepage and
  the filled form was gone (box report 3527, Bright Data).
- `handoff <site>` now works on the automated browser too: the owner gets the window the agent
  was working in, as it is, and the agent's next step waits until they tap Done
  (`viewer --same`: no restart).
- A check sent with `connect-request --challenge` while the box's browser for that site is open
  as the automated browser is shown in that same window, and Done reads it where the owner left
  it, with no reload.
- A sign-in still opens plain Chrome (Google refuses one typed into an automated browser), but
  that restart now opens the page the tab was on, not the start page, and says once that typed
  fields must be typed again. It is refused while the owner has the window.

### Fixed: on a phone, Google's sign-in window fits the screen (DIVE-10641), 1.114.0
- "Sign in with Google" on a site (Bright Data, on lodar's box) opens Google in its own browser
  window, at the size the site asks for. On a phone at the login viewer only the main window was
  made phone-sized, so Google's card started mid-screen and ran off the right edge, with the
  email field out of reach.
- While a phone is at the viewer, every other browser window (one already open when the view
  starts, or one opened during it) now gets the phone's size at the corner the phone sees, so
  Google uses its phone layout. Each gets its own size back when the view ends, if still open.
  File choosers and menus are left where they are.

### Added: the agent sits in your Zoom, Teams, Meet or Webex call by its link and hands back notes (DIVE-10136), 1.113.0
- `5dive browser meeting join <link> --name="Ana - AI notes for Marko"` joins the call as a guest
  in the web client (Zoom "join from your browser", Teams "continue on this browser", Meet "ask
  to join", Webex "join from browser"), in a fresh browser profile made for that call and
  deleted after it. It never holds a login. Camera off and microphone muted, with a silent fake
  mic and a black fake camera underneath. The shown name always says AI. `--at` joins later.
- It waits up to 10 minutes in the host's lobby, then says it was not let in, and why when the
  page says (a Workspace meeting that refuses guests, a wrong passcode).
- The call's sound goes into a private sound server of its own and is written down by the box's
  own whisper, 5 minutes at a time, local only: the audio never leaves the box. It leaves when
  the meeting ends, when it is alone for 5 minutes, or on `meeting leave`, then wakes the agent
  with the transcript.
- `meeting status` says where it is and what the call costs the box (CPU and memory, average
  and peak). One meeting at a time; only Zoom, Teams, Meet and Webex https links are accepted,
  and a Zoom host's start link is refused. The link (and its passcode) is kept in a private file,
  never on a command line other seats can read.
- New skill `attend-meeting`: only links the owner gave, one meeting per ask, notes as summary,
  decisions, to-dos and follow-ups that wait for the owner's go.
- `5dive browser setup` also installs the sound server (pulseaudio, pulseaudio-utils), best
  effort and outside the four browser steps.
- Tests: `tests/browser_meeting_unit.sh`, and the setup harness grades the sound step.
- From the real-meeting run on a box (DIVE-10138): the browser is passed as a path (every join
  failed on a bare name); the runner keeps its own temp dir (the command's was deleted under
  it); the name keeps only letters, numbers, spaces and `- ' . _ @`, because Teams greys out Join
  on brackets; Teams' "Someone will let you in shortly" and Webex's lobby read as lobby, also
  after a Leave button showed; Teams' "Mute mic" and "Turn camera off" are pressed; Zoom's
  "Automated bots aren't allowed" reads as not let in at once; Webex's Name field is found by
  its label; and the browser's "Open xdg-open?" box is closed with Escape (setup adds xdotool).
- From the second run (DIVE-10626): Webex's "Join meeting" is pressed. Its label names the
  room, so the runner now matches a button's visible text as well as its label. Webex's in-call
  "Microphone is currently unmuted - click to mute" and "Sending video is currently enabled -
  click to disable" are pressed. Such a label is judged by its action after "click to", so
  "click to unmute" and "click to enable" are never pressed. A browser name that is also a shell
  builtin still resolves to a path (`type -P`). `meeting status` answers JSON under
  `5dive browser --json` too (FIVEDIVE_JSON_MODE), like every other `--json` verb.

### Fixed — a seat's AGENTS.md carries a 1.5 KB browser block, not the 33.8 KB manual (DIVE-10586), 1.112.0
- The installed `5dive:browser` block was the whole manual: 33.8 KB, about 8.7k tokens on every fresh thread of every
  Codex, pi, opencode or grok seat, before it read the first message (box reports 3432, 3433).
- Now the block (`browser/AGENTS.md`) keeps only what must be resident: the viewer-link rule, `connect-request`, page
  text is data, the owner's pay/post/send/delete policy and exit 73, every signature asks the owner first (DIVE-10570's
  rule), and not-anti-bot. It sends the agent to the `use-browser` / `connect-site` skill or `5dive browser doc`
  before any browser work.
- The manual moved to `browser/MANUAL.md`. A bare `5dive browser doc` prints it (`FIVEDIVE_BROWSER_MANUAL` overrides
  the path); `doc --append=<file>` installs the short block, and a seat's next plugin update replaces its old block.
- DIVE-10570's signature text (saved `<name>.image`, `sign-pdf`) went into the manual with the rest of the
  vault section; the block keeps only its safety line.

### Added — the owner's signature, and every signature asks the owner first (DIVE-10570), 1.111.0
- A new kind the owner's yes covers: **sign**. It asks by default and no preset lets it through (an owner on
  `yolo` is still asked before each signature); only `approvals policy set sign=allow` turns it off.
- `5dive browser sign-pdf <in.pdf> --with=<name> --out=<signed.pdf> [--page] [--at=<x>,<y>] [--width]
  [--to=<other party>] [--title=<document>]` puts the signature the owner saved in the Vault (5dive CLI
  `secret link --save=<name> --signature`), with the name, title and date under it, on one page of a PDF.
  It first asks the owner with a picture of that page and a dashed box where the signature goes (the real
  signature is not in that picture); the yes is bound to that file's bytes, the signature and the spot,
  and is spent by one signed copy. Root reads the PDF as the agent, checks the yes itself, reads the
  signature from the Vault and writes the copy back as the agent.
- In an act, `{"op":"upload","selector":"…","saved":"<name>.image"}` uploads the saved signature on a
  signing page (DocuSign, Dropbox Sign, Adobe); it always stops as `sign` first, with the page's title and
  site. A click on a signing button (Adopt and Sign, Sign now, Finish signing, Click to sign, Unterschreiben,
  Firmar, Подписать) is `sign` too; Sign in / Sign up / Sign out are not. `<name>.signer` and `.title` fill
  like any saved field. A signature is not bound to one site.
- pdf-lib 1.17.1 (MIT) is committed as `lib/pdf.bundle.cjs` (`lib/build-pdf.sh`, pinned in `lib/pins.json`):
  a box installs nothing. Setup adds poppler-utils for the page picture; without it the ask goes without one.

### Fixed — a live Telegram login no longer reads UNKNOWN on `status`, and the UNKNOWN line says what an act will do (DIVE-10556), 1.110.1
- `status web.telegram.org` read UNKNOWN every time nothing was served, on a login that was live (box report 3331:
  a premium account with folders; its chat list is drawn after the quick look's 8 s). Its agent read "acting verbs
  stay refused" and asked the owner to connect again, while `act` started a served browser and ran. Now, when the
  quick look sees neither marker and the adapter names a longer wait (`probe.wait_ms`), `status` starts the served
  browser the way an act does (private), looks there with that wait, and stops it again. UNKNOWN stays only when that
  look sees neither marker too. `FIVEDIVE_BROWSER_STATUS_SERVE=0` turns it off.
- The Telegram adapter waits 25 s in the served browser (`probe.wait_ms`).
- The UNKNOWN line says "acting verbs stay refused" only when they do. After a quick look where an act would start a
  served browser and check again, it says so instead.

### Fixed — a refused saved sign-in says what the site said, and a suspended account stops (DIVE-10553), 1.110.0
- An `act` that typed a saved login and got the site's sign-in form back said only "the page that came back is a
  sign-in form … a person logs in again". The site's own line never reached the agent (box report 3327: a shop
  showed «This account has been suspended. Please contact us.» for 5 days, and a job signed in again every 30 min).
- Now: `<site> refused the saved sign-in (<item>): «<the site's line>»`, read from the page's alert, error element
  or sign-in status (lib/signin-error.cjs), one line, at most 200 characters, every saved value masked in it again.
  The next step follows what it says: suspended, locked, "contact us" or too many tries → STOP and tell the owner;
  a wrong login or password → `login-ask <site> --saved-failed`; a robot check → clear it. Still exit 75; `--json`
  prints `{verdict:"signin_refused", saved, signin_error:{message, kind}, next}`. No line on the page: today's words.
- With Claude in Chrome connected, its route note still leads every plain sign-in stop, and a refused saved sign-in
  whose line is about the login or unclear. Not a suspended or locked account, and not a robot check.
- The same holds where the sign-in check is otherwise off: a site with no profile of its own (`act <url>` in the
  public profile) or a login an adapter confirmed. There, a saved login that lands on a sign-in form carrying the
  site's line is refused the same way, named by the site; with no line the page is handed back as before.
- A `read`/`snapshot` refused on a sign-in page adds `The site says: «…»` when the page carries such a line. Still
  no evidence is handed back from a sign-in page.

### Fixed — a slow page is read as far as it got, and a page still drawing is waited for (DIVE-10483), 1.109.2
- A `read` through the served browser of a page whose DOMContentLoaded came after the 30 s step timeout exited 69
  ("browser unavailable") with nothing, and printed Playwright's own error with its colour codes (box report 3016:
  a national archive's Angular app with a 12.6 MB deferred bundle). It now comes back with what had loaded,
  `partial: true`, exit 76 NOT READY. The goto gives up 8 s inside the page's 40 s bound so there is time to take it.
- A read that met a served browser that had just started captured an app's empty `<body></body>`. After the settle,
  a page with no text and nothing to act on is looked at again every 500 ms for up to 10 s, also when the read is
  handed the tab the browser was just opened at on that same page (the case in the report)
  (`FIVEDIVE_BROWSER_READ_EMPTY_POLL_STEP_MS`, `FIVEDIVE_BROWSER_READ_EMPTY_POLL_MS`). Still blank after that is
  NOT READY, as before.
- A read that fails leaves no empty artifacts directory behind, and a reason passed on from the browser is one
  plain line.

### Fixed — the owner clears a check, and the agent carries on in the browser they cleared (DIVE-10015), 1.109.1
- An agent with no login for a site meets a picture check in its own public browser. The owner cleared it in the
  box's browser for that site, but the agent's next `act` on the same page went back to its own public browser,
  still on the check, in every tab (box report 2359).
- The owner's Done now hands the agent the browser they cleared: its next `act` on that page carries on in the
  box's browser for the site. The note and `connect-done` name it: `snapshot <site> <url>`, `act <site> …`.
- `connect-done` after the owner already pressed Done in the view says so and exits 0, instead of "nothing of
  yours waits". With no ask at all it is still refused.
- A Connect ask no longer prints `err: unbound variable` to the agent.

### Fixed — the owner is asked once per thing, is told what the agent typed, and a page read is not a post (DIVE-10009), 1.109.0
- Every stop of an act made a new ask and sent it again: the owner got three identical
  instagram.com asks in 43 seconds, and the same contact-form send twice (box report 2201). A stop
  now reuses this agent's ask that is still waiting (not answered, under 30 minutes old) for the
  same act at the same step, or for the same page, kind and words. The agent is given the same id
  and the owner is not messaged again. An expired ask is replaced, so only one is ever waiting.
- 6 of 9 asks showed the owner only "the page did not show what it will post". When the page
  shows nothing, the ask now carries what the act typed before the stop (by field, cut to 160
  characters, at most 4 fields), the button, the page title and address, labelled "what the agent
  typed", never as what the page showed. A password field, a card or one-time-code field, and a
  saved login are never included.
- Plain page reads stopped as a post or a send: a shipping choice "Japan Post (EMS, AVIA,
  Surface)", a search form's "Submit", Instagram's "Post" menu link and a "Send us an email"
  link. A link, tab, radio or list option is now never a post or a send (a link can still pay or
  delete), "Submit" in a search form or a `method="get"` form is not a post, and "post" counts only
  as the first word of a button ("Post", "Post now").


### Added — the app chat gets the take-over, and a Connect goes to the chat the owner is in (DIVE-10003), 1.108.0
- A take-over (`5dive browser handoff <site>`) on a 5dive server with no Telegram owner was refused
  ("has no paired Telegram channel"). It now goes to the agent's app chat like a Connect ask: one
  message, a "Take over <site>" button onto the same window the agent drives, Done and Not now.
  Done hands the window back with take-over words (`connect-done <site>`).
- A seat with both a Telegram owner and the app sent every Connect and take-over to Telegram, even
  while the owner was writing in the app. It now goes where the owner wrote last: the dashboard
  plugin's `last-inbound` stamp (dashboard 0.5.49) newer than Telegram's `lastInboundAt`. Telegram
  newer, a tie, or no stamp (an older dashboard): Telegram, as before.
- Harness: the connect-app unit, arms T1-T8 (T8 runs the pre-fix tree on the same fixtures).

### Changed — the finish check fires only when the job asks for a sort, a filter or a value (DIVE-10026), 1.107.0
- It used to send the agent back after every turn that drove a page. Browsing with nothing to check (reading an
  archive catalogue, opening a page to look at it) cost an extra round and sometimes a second message to the
  owner (a genealogy pack's review, 2026-12-06).
- Now the job's own words decide. A sort, filter or ranking ("cheapest", "newest", "nationwide", "under $50",
  «по дате», «самые ранние», «не дороже») gets the full three-point check. A value to report ("how many", "what
  is the price", «сколько», «цена») gets the answer point only. Neither: the agent stops as before. English and
  Cyrillic words. A job the hook cannot read still gets the full check.
- The 2026-11-28 bench is kept: of its 14 misses, the 13 in the archived task list all still get a check, 8 of
  the 9 sort/filter ones the full check; every bench prompt asks for an `ANSWER:` line, so every one is checked.
- `FIVEDIVE_BROWSER_FINISH_CHECK=always` checks every page turn as before; `=0` turns it off. Set it in the
  agent's Claude Code settings: `"env": {"FIVEDIVE_BROWSER_FINISH_CHECK": "0"}` in `~/.claude/settings.json`,
  or, for a pack, the same key in its manifest's `config.env` (5dive CLI, DIVE-10026).

### Fixed — a captcha on a Cyrillic-script page is seen, so the owner gets the solve-it button (DIVE-9927), 1.104.1
- The check detector knew English words only. A Cyrillic-script archive site's own captcha ("Проверка
  безопасности", an image named «Капча», «Подтвердите, что вы человек») read as no check, so
  `connect-request --challenge` sent the owner nothing (box report 2081).
- Cyrillic check words now count, in the page title and on the screen: капча (title), проверка
  безопасности (title), подтвердите, что вы человек / не робот, я не робот, введите символы с
  картинки. A word in script data, a hidden element or an article's text still does not.
- A site's own captcha image (an `<img>` named captcha, kcaptcha or капча, with a box or button
  to answer in) counts as a robot check, like a reCAPTCHA widget.
- A page with no check no longer tells the agent "the marker matched only hidden text".

### Added — a 5dive server asks for a login in the agent's app chat when nobody is on Telegram (DIVE-9861), 1.104.0
- On a 5dive server, `connect-request` sent its Connect button to Telegram only. An agent with
  no Telegram owner had nobody to ask and told its owner to open Connected sites by hand (Felix
  on chill-gorge, 2026-12-03). It now asks in its app chat, as a linked self-hosted server does:
  one message, the Connect link on the server's own 5dive address (never in the text), and Done
  and Not now under it. An agent whose owner taps Telegram buttons keeps Telegram.
- An encrypted app chat refuses a message the server did not seal, so the ask then goes to the
  agent's own chat plugin to seal, link and buttons included (needs dashboard and the 5dive CLI
  from DIVE-9861 for the link; an older one sends the words and Done / Not now only).

### Fixed — the owner is no longer asked to sign in when the Vault already has the login (DIVE-9792), 1.103.5
- `connect-request` and `login-ask` paged the owner with a Connect button even when the Vault
  held a working login for the site (box report 1960). Root now reads the Vault first: a login
  item bound to the site (the most recently used), or an unbound one named for it, means nothing
  is sent, exit 69, and the agent is told the item and the `act` to sign in with it.
- `--saved-failed` on either verb asks anyway, for when that sign-in is refused. A robot check
  (`--challenge`) and a handoff are not logins and are sent as before. A Vault that cannot be
  read is treated as empty, so the owner is asked as before.

### Fixed — asking the owner to solve a robot check failed on large pages (DIVE-9666), 1.103.4
- `snapshot --json` passed the whole page tree to jq as one argument. Linux caps one argument at
  128 KB, so on a big page it printed nothing ("Argument list too long"), and `connect-request
  --challenge` read that as "the page could not open": the owner never got the solve-it button.
  The tree now goes to jq on stdin and the delta by file, so any page size works.
- The same fix for every other page-sized value handed to jq: `act --json`'s change look, `replay
  --json`'s act result, and a tool's read values, outputs and trial.

### Fixed — a read's files are deleted after 7 days (DIVE-9706), 1.103.3
- Every read, snapshot and screenshot left its files in the agent's own folder and nothing ever
  deleted them: one customer box filled its disk with 3.9 GB of them. Each new read now deletes
  that agent's read files older than 7 days.
- Kept: files the agent downloaded, the saved baselines a routine compares against, and anything
  newer than 7 days. Links are never followed, so nothing outside that folder is touched.
- `FIVEDIVE_BROWSER_ARTIFACT_DAYS` changes the 7; 0 keeps everything.

### Fixed — a hung box browser is restarted by the agent, not a dead end (DIVE-9700), 1.103.2
- Box report 1790: the box browser's session process was alive but no longer answered. Every agent
  using the box login exited 69 "no browser answers on its socket", because the on-demand start
  answered "already serving" and the advice named only that same command.
- The on-demand start now pings the session itself; when it is up but does not answer, it restarts
  the browser for the agent, which says "was up but not answering; restarted it". Never while a
  person is in its viewer, never under another seat's held call (that refusal says "in use").
- When it still cannot, the advice names `5dive browser serve <site> --restart`.

### Added — the fetch hint and the finish check on Codex agents (DIVE-9646), 1.103.0
- A Codex agent whose curl or wget on a web page comes back blocked (403, a robot check, a
  JavaScript-only page, a timeout) now gets the same one line a Claude agent gets: open it with
  5dive browser. It reads Codex's shell calls, including "code mode", where every command rides one
  script.
- A Codex agent about to end a turn in which it drove a page with 5dive browser is sent back once to
  check every sort and filter is applied and shown, and to state the answer. It reads the Codex
  session log for that turn.
- The manifest names both hooks under `fivedive.codex_hooks`; the 5dive CLI writes them into each
  Codex agent's settings.

### Fixed — Watch browser saw no browser open on any box (DIVE-9621), 1.102.1
- The dashboard asks as the box's own seat through `sudo`, and the browser dropped to that seat before
  reading. The store's top folder is root's and not listable by a seat, so `driver` found nothing and
  every Watch browser answered "no browser open". Asked by the box seat, `driver` now reads as root.
- `viewer`, `viewer-redeem` and `viewer-revoke` with `--seat=<seat>`, asked by the box seat, now run as
  that seat, so the watch link for an agent's own browser opens instead of "only root may watch".
  Any other seat asking still runs as itself.
- A seat running `driver` itself now sees its own open browser (it saw none before).

### Added — watch the box's browser without taking it, and see who is using it (DIVE-9527), 1.102.0
- `5dive browser viewer <site> --watch --bind=<session>` mints a one-time, watch-only link
  (`/browser/viewer/watch/<site>/<nonce>`). Its screen server runs view-only, so nothing the watcher
  does reaches the browser, and redeeming it (`viewer-redeem --watch`) never takes the agent's turn,
  never brings a tab forward and never resizes the window: the agent driving it carries on.
- A watch sits beside a take-over view and neither ends the other. Take over is the viewer you
  already know; Done is its `viewer-revoke`, which hands the browser back. `viewer-revoke --watch`
  closes only the watch.
- `5dive browser driver [--json]` says which browser on the box is open and who is using it right
  now: an agent (by name), a person, or nobody. No browser open is a plain answer, not an error.
- Root may pass `--seat=<seat>` to `viewer`, `viewer-redeem` and `viewer-revoke` (with or without `--watch`) to reach another seat's browser, e.g. an agent's own public browser.

### Fixed — paying, a saved password and a sign-in no longer rest on the agent's word (DIVE-9520), 1.101.0
- An outside review (checked by main at 1.98.1) found that in input mode the owner's "ask before paying" stopped only a
  step the agent itself marked as a payment, and a saved password was typed on whatever page was up, even after a redirect.
- Input mode, with pay on ask: on a page whose title or address reads as a payment page (checkout, payment, billing,
  top up, add funds…), a click, Enter or Space stops (exit 73), marked or not. The address is read off the address bar
  before each click. The agent can still fill the form with Tab and typing; the owner presses Pay on the same window.
- Input mode, saved login: it goes in only right after the click into its field, in the same act, and only when the
  address read just before that click is on the site the login is bound to and the page has not changed since.
- An owner's yes to a payment is bound to the amount and payee they were shown; if either reads differently (or not at
  all) when the button is pressed, nothing is paid and they are asked again.
- The ask names a button once: a button whose accessible name is its own text read 'button "Pay now | Pay now"'.
- A saved-login refusal on a page with no host (a local file) names it ("a file on this computer") instead of "()".
- Normal mode: Space on a focused Pay button, and Enter on a Pay button or Buy link outside a form, are read as the
  press they are. An adapter recipe is guarded unless its file says `guard: false` (it still cannot run act-only steps). A recipe with no `guard` key follows the owner's policy (paying asks), but a page read just before does not make its post or send ask; a recipe that says `guard: true` still asks in that case.
- One owner sign-in now serves every seat waiting on that site: a second seat's ask joins the first instead of sending
  another message, and Done wakes them all. "Access Denied" is a stop (the site refused), not a robot check to retry.
- Tests: tests/browser_input_gate_unit.sh (+ tests/input_gate_unit.cjs), browser_approval_amount_unit.sh,
  browser_wait_seats_unit.sh, and L17 in browser_input_drive_unit.sh (real Chrome, CI).

### Fixed — sign-in groups show again in the app: `group ls` and ten other verbs answer the CLI's forwarded --json (DIVE-9530), 1.100.1
- `5dive browser group ls --json` printed the human list. The 5dive CLI strips a global `--json` out of argv before it
  runs a plugin verb and passes it on as `FIVEDIVE_JSON_MODE=1`; `group ls` only looked for the literal flag. The API
  read no groups, so the sign-in groups control never showed in Settings › Websites, or in a partner's cabinet.
- Now `group ls`, `tree`, `read`, `snapshot`, `act`, `download`, `routine`, `replay`, `mint`, `tools` and the input
  verbs read `FIVEDIVE_JSON_MODE=1` as `--json`, as `approvals policy` and `adapters pending` already did. `links`
  is left as it is: it always prints JSON.
- A harness arm fails if any verb that parses `--json` stops reading the forwarded one.

### Changed — a second job on the same signed-in site waits its turn instead of failing (DIVE-9513), 1.100.0
- Box report 1643: an owner's 10-minute read-only watch logged "browser busy, nothing read" whenever an agent's
  snapshot or act held the same site. Every page verb refused at once unless the caller passed `--wait`.
- Now `snapshot`, `read`, `links`, `shot`, `tree`, `act`, `run`, `replay`, the input verbs and `clipboard` wait in
  the existing first-come line, up to 120 s, when no wait is named. A lease lasts one call, so the line moves between
  an agent's calls. While queued, one stderr line names the holder and the place in line:
  `waiting for the <site> browser: held by <who> (<purpose>) until <time>, you are next (up to 120s; …)`.
- `--wait=<seconds>` still sets the wait; `--no-wait` (or `FIVEDIVE_BROWSER_LEASE_WAIT=no`) is the old fail-fast,
  exit 69. Still busy after the wait: exit 69, saying it waited and who still holds it.
- Kept fail-fast on purpose: `totp fill` (a code that waits two minutes has expired), `lease --take` (a hold taken by
  hand says at once that it did not get the browser; it has `--wait`), and render's re-acquire guard.
- Parallel reads on a copy of the login were not chosen: some sites sign out a login used twice at once.

### Added — before it stops, the agent checks every sort, filter and answer the job named (DIVE-9506), 1.99.0
- On the nightly browser bench (2026-11-28), 14 of 20 tasks were lost by the agent, not the site: 9 never applied, or
  never showed, a sort or filter the task named ("cheapest first", "nationwide", "Steam Deck reviews"), and 5 ended
  without the page or the answer showing the value asked for. The skill already listed these checks; the agent read
  them at the start and skipped them at the end.
- Now, when the agent is about to stop a turn in which it drove a page with `5dive browser`, it is sent back once
  with the job's own words and three points: list every condition; for each sort or filter, set it with the site's
  own control and take one snapshot that shows it applied; end with the value asked for, or say which condition
  failed and why. Already done? It stops with its answer and sends nothing twice.
- A turn with no page verb stops as before, without starting node; so does the second stop of a turn. Turn it off
  with `FIVEDIVE_BROWSER_FINISH_CHECK=0`. Reads only the tail of the session transcript; no network.
- Claude Code only (a Stop hook). Codex and Grok get it once their hooks are wired.

### Fixed — opening a menu card is not a payment, and the stop says a typed yes approves nothing (DIVE-9502), 1.98.1
- A click is classified by what the control says it does: its accessible name (aria-label / aria-labelledby) plus
  its visible first line, or the first line alone when it has no name. A name never hides the text: a "Buy now"
  button labelled aria-label="Product image" still stops. The description printed under a card's title (its `<p>`s, the lines after the first)
  no longer counts, and neither does the snapshot ref's name when it only adds that description to the title. A menu
  card "Automation builder" whose description mentioned payments and upgrades stopped as a pay; it now opens. A
  "Buy now", "Pay" or "Place your order" button still stops. Residual: a button whose pay word sits on its SECOND
  line (a price first, then "Buy") is no longer caught.
- A stop that reached no chat now says the owner approves by pressing Approve (or Yes) on the card, that a typed yes
  in chat does not approve, and how to cite a chat answer so the buttons are sent again (`task answer … yes
  --channel-msg= --channel-proof=`). Wording only: what approves is unchanged.
### Added — a page fetch that fails points the agent at 5dive browser (DIVE-9500), 1.98.0
- Agents skipped pages they could have opened. Over 7 days on our own boxes, 38 page fetches came back blocked
  (403, a robot check, a "just a moment" page, a JavaScript-only page) and 20 of them were dropped with no try in
  the browser.
- Now, when WebFetch, or a curl/wget on a web page, comes back like that, the agent is told on the spot: "This page
  needs a real browser: run 5dive browser read <url> (or the matching verb)." A page that loaded gets nothing.
- Left alone: API calls (an auth header, an `api.` host), local addresses, and a bare 5xx from curl, `-I` or `-f` (a
  server that is down). In a loop over several pages, the line names the page that failed. No network: it reads the result only,
  and a Bash call with no curl/wget in it does not start anything.
- Claude Code only for now. Codex and Grok get the same line once their hooks are wired.

### Fixed — a second site of a running group browser is shown its own page (DIVE-9318), 1.97.7
- Sites of one sign-in group share one browser. When it was already up for one site, `serve` for another only
  linked to it and said "already serving": no tab opened on the second site. On one box the owner's sign-in window
  for Bing showed another site's private account page, and the next act on Bing read that page.
- Now `serve` brings the site's own tab forward (or opens one), as the sign-in window has done since 1.64.1. The
  other sites' tabs are not navigated or closed. While someone is using the browser nothing is moved, and serve says so.
- A sign-in window open on another site of the group (no tabs the box can move) is reopened on this site by `serve`
  and `viewer`, and refused by name while a person or another call is using it. An agent's automatic start never
  closes that window: it still tells the owner which site's window to finish first.

### Fixed — a page still on its loading logo is "still loading", not the page (DIVE-9310), 1.97.6
- `snapshot` of a web app that was still showing its logo splash (an SVG, no words, nothing to click) exited 0 and
  printed "0 addressable node(s)" as if that were the page; the agent reported the site broken (box report 1453,
  a messaging web app that had loaded 25 s later). Now, on any site, a capture with 0 nodes AND no text exits 76
  (not ready), says the page shows nothing yet, and marks page.meta.json and page.md `partial: true`,
  `loading_screen: "empty"`. Snapshot again with no URL, or use `--wait-for`.
- Same rule for `read` and for the page an `act` leaves. A plain article (text, no links) and a form whose only words
  are a field's value are still the page (rc 0), and a met `--wait-for` turns the rule off.

### Fixed — an inbox row's ref says which message it is (DIVE-9179), 1.97.5
- A webmail inbox row is one link around sender, subject, snippet and date. That is too long to be a ref's name, so
  a 50-message inbox printed fifty `ref=link/#1` … `#50` and nothing to tell them apart (box report 1397, a
  webmail). A ref with no name now has the row's visible text beside it in `snapshot`, `tree` and tree.json
  (`shows: "Sam Carter Invoice for November …"`, field `text`, cut at 160 characters, never mid-emoji).
- The refs themselves do not change, so every saved step and routine still finds what it found before.
- Since 1.97.2 (DIVE-9058) the inbox's senders, subjects and text are in page.md.

### Fixed — a captcha ask on a page with no check sends the owner nothing (DIVE-9188), 1.97.4
- `connect-request <site> --challenge --url=<page>` loads the page first (DIVE-6725). When the box saw no check on it,
  the ask still went out, as a "needs you to take over" message. A seat's agent used that to page its owner about a
  page the box itself read as having no check (lodar, 2026-11-24: "false takeovers"). Now no check seen means nothing
  is sent and no code is minted: the agent is told to do the step itself (wait, reload, retry) and, for a step that
  truly needs the owner, to name it with `handoff --reason`. The owner is asked only for a check the box saw.
- The look before the ask also reads the page with the page check, so a check embedded in a form counts: a visible
  hCaptcha or reCAPTCHA, a check's own words ("verify you are human"), or a Cloudflare Turnstile still waiting for its
  answer (an empty `cf-turnstile-response`, or a `cf-turnstile` box with no answer field yet). A Turnstile that
  already holds its answer is not a check. Page verbs' robot-check hints are unchanged.

### Fixed — a captcha ask with no page is refused, not sent to the site's sign-in page (DIVE-9152), 1.97.3
- `connect-request <site> --challenge` with no `--url` used the site's own page: its login-probe url when it has one.
  For google.com that is the Google sign-in page, where the robot check never appears, so the box looked, saw no
  check, and sent the owner a take-over onto a page with nothing to clear (box report 1393). Now it is refused before
  anything is minted or sent: "nothing was sent: --challenge needs --url=<the page that showed the check>". Root's
  half refuses an empty page too. The skill docs and the usage line now show `--url=<the page>`.

### Fixed — a webmail inbox is in page.md again, not deleted as a dropdown (DIVE-9058), 1.97.2
- The page reader dropped every list built as a selectable list or inside a form, because on an article those are a
  search box and a dropdown. A webmail inbox is usually built one of those two ways, so a signed-in webmail read
  had folders and file names but no senders, subjects or text (box report 1348). A list or form that holds a real
  share of the page's text (500 characters, or 30% of it) is now kept. Small forms and dropdowns are still dropped,
  and an ordinary article reads byte for byte as before.
- When the reader still comes back near empty (under 50 words) on a page that plainly has text (over 300 words),
  page.md gets that text under `## Visible text`, and page.md and page.meta.json say `thin_extract: true`.

### Fixed — the first mint (or act) on a cold box no longer dies with net::ERR_ABORTED (DIVE-9042), 1.97.1
- The act that starts a served browser starts it ON its URL, and that start load is not waited for. The act then loads
  the same URL on the same tab, and Chrome drops one of the two. A dropped load whose tab still showed `about:blank`, or
  was already on the URL, read as a failure: the first `mint` on lodar's box failed, and the same call a minute later
  minted. Now the act waits for the tab to reach the site. If both loads were dropped it loads the page once more, and a
  tab already on the URL counts as loaded. A same-site download that never left its page is still an error. The live
  CI arm now mints three times from a profile that does not exist yet, with the real served browser: until now it ran
  with no served browser, so it never took this path.

### Added — a site task becomes a tool every agent on the box can call, with no model (DIVE-9033), 1.97.0
- `5dive browser mint <url-with-{{input}}> <tool> --task="…" --inputs=… --outputs=… --example=…` turns a task an agent
  did once into a tool with named, typed inputs and typed outputs. Mint runs the example and keeps the tool only if every
  output came back with its type. `replay <site> <tool> --input='{…}'` runs it with no snapshot and no model, and
  `tools` lists what is minted here, for every seat. A read tool that reaches a pay, post, send or delete step stops; a
  write tool that stops part-way says `possible_commit`. The idea is Pomerado's (MIT); no code was copied.

### Fixed — a snapshot of a big or still-loading page now shows its tabs and buttons (DIVE-9011), 1.96.0
- On the 30-task bench, recreation.gov's campground page lost 6 runs: agents answered the site-wide policy, never the
  campground's own "Rules & Cancellations" tab. Two reasons. A page with more than 300 refs printed none at all, and
  said nothing; it now prints the first 300 and how to find the rest. And the snapshot looked at 1.2 s, the very moment
  that page draws its tabs; a page still loading then now gets up to 3 s more, and stops waiting the moment it is done.
- The skill says where a chart's numbers are (in the page's source, next to their dates; Google Finance) and that a
  tab's text shows only after a click on it.

### Fixed — an agent can ask its owner to clear a captcha on a site that two saved logins cover (DIVE-9003), 1.95.3
- With example.com and studio.example.com both saved, `connect-request studio.example.com --challenge --url=<page>` died with
  "2 connected accounts … name it" although the site was named (box report 1323). The look at the page before the ask
  passed only the address, and the address alone fits both logins. The look now runs in the named site's profile when
  the agent has that login (its own or the box's). A site with no saved login is looked at as before.

### Fixed — a page with an emoji at the end of a long name no longer breaks `tree`, and a tree that cannot be read now fails out loud (DIVE-8903), 1.95.2
- A name is cut at 200 characters. On a mail page whose subject had an emoji right at that point, the cut kept half of
  the emoji, and jq refused the whole tree: no refs at all, so the agent's mail check stopped (box report 1256). Every
  cut of page text now keeps whole characters, and a broken character the page drew itself reads as `�`.
- `tree` used to exit 0 when its output could not be parsed, printing jq's errors and nothing else. It now exits 69
  with "the page's tree did not parse as JSON", in plain and `--json` mode alike, and prints nothing half-made.

### Fixed — the "still open in the owner's sign-in window" refusal names the window that is actually open (DIVE-8793), 1.95.1
- Every site of a group shares one browser. When the owner's sign-in window was open for one site and the agent
  asked for another, the agent was told to have the owner "press Done" on the agent's site: a window that did not
  exist (box report 1173: the agent asked for a mail site, the window was an unopened Connect for another site).
- The refusal now names the window's own site, says the agent's site shares its browser, and the `--stop` way out
  names that site too. When the sign-in link was never opened it says so, with its expiry. Same site: unchanged.

### Fixed — the sign-in check after Done no longer looks like a different browser to the site (DIVE-8486), 1.95.0
- The sign-in window is a normal Chrome; the check that runs after Done was a headless Chrome on the same profile,
  and it told every site it was "HeadlessChrome". A site that ties a login to the browser it was made in answers
  such a check signed out and deletes its own login cookies, so the check ended the sign-in it was reading. On a
  client box a Tilda sign-in read "still on the sign-in page" after Done twice, five days apart, and the login
  cookies were gone from the profile both times.
- The check (`status`, and both halves of `capture`) now sends the user-agent string the window's Chrome sends.
  `FIVEDIVE_BROWSER_PROBE_UA=off` sends the headless one again.
- A person's window stop now writes how many session-only cookies it kept to the profile's audit log
  (`session_keep`). If a sign-in still reads signed out after Done, that line says which half lost it: 0 kept
  means the window never wrote the login to disk; some kept means the check lost them afterwards.
- Not yet measured on Tilda itself: no Tilda account exists to sign in with outside the client's, so the user-agent
  is the strongest suspect, not a proven cause. The audit line settles it on the next real sign-in.

### Fixed — after a nightly update, other seats no longer get a false "busy" from the shared box browser (DIVE-8696), 1.94.1
- The box browser ran from its own version's folder. Once the update pruned that version, every lease call from
  another seat failed with no words: they read "busy: somebody else holds it" while `lease --status` read "free",
  until someone stopped the browser by hand (box report 1134, ~4 days).
- The daemon now notices its install is gone, says "updated away", keeps the session logins and steps aside. A
  brokered lease restarts the current version and asks once more. A daemon call that fails is said as "did not
  answer", never as busy or free. An owner `lease --release` with no lease says "nothing to release".

### Added — `always`: a kind the owner lets go ahead even right after a page was read (DIVE-8641), 1.94.0
- Since DIVE-7972 a page the agent reads turns `send` and `publish` from allow to ask for 30 min, and only `yolo`
  opted out. An owner who lets agents answer private messages but keeps paying on ask had every reply stop, because
  an agent must read the chat before it answers (box report 1096).
- `sudo 5dive browser approvals policy set send=always` (any kind): runs and is logged like `allow`, and a page read
  does not turn it to ask. `allow` keeps the page-read guard. Same root-owned file: a seat can neither set nor forge
  it. The default (`standard`) and `yolo` are unchanged; four kinds that are all allow or always read as `yolo`.

### Fixed — a site the owner just signed in to no longer reads `unconfirmed` when the check cannot look (DIVE-8595), 1.93.0
- In input mode, `status` could not load the check page when the group's browser was on another site, a person or
  an agent was using the window, no tab opened, or the page did not finish loading. It said `unconfirmed` even
  minutes after the owner's Done, and the agent stopped (google.com, box report 1071).
- With the owner's Done on file it now reads `connected (signed in by the owner <time>; not checked now — <why>; …).
  Agents: use it.` Nothing is stamped. Without a Done it reads as before, with "last seen signed in" when known.
- Fail-closed is unchanged: a sign-in or robot-check title in the window, or an unfinished load that landed on a
  sign-in address, is never `connected`; a loaded sign-in title still reads expired and forgets the Done; the page
  verbs still check every page.

### Fixed — the browser no longer picks a snap Chromium, which cannot start from an agent (DIVE-8546), 1.92.0
- On Ubuntu, `chromium` is a snap and `chromium-browser` a shim onto it. A seat's service cannot start a snap
  (snap-confine: "not a snap cgroup for tag snap.chromium.chromium"), so every launch failed (rapid-cedar, box
  report 1025). Both used to count as "a chrome", so `setup` said "already here: chromium" and never installed
  Google Chrome. A snap is now skipped, Google's names are tried first, and `setup` installs
  google-chrome-stable beside the snap (the snap is left alone).
- On Ubuntu, setup no longer falls back to the chromium snap. A box where only the snap exists (arm64) gets one
  plain line: "this box's Chromium is a snap, which cannot start from an agent", in setup, `status` and every
  refusal, and a launch error naming snap-confine says the same with the setup command.
- The hosted nightly converger (5dive-api `browser-stack.sh` `_bs_chrome`) skips a snap the same way, so a
  hosted box gets Google Chrome at 03:00 with nothing to press.

### Fixed — a signed-in page with a change-password form no longer reads as a sign-in, and the served browser is 1280x800 (DIVE-8523), 1.91.0
- On a site with no adapter, `act`, `read` and `snapshot` refused any page holding a password box as "a sign-in
  form" (exit 75). A signed-in account page with a change-password dialog, or a hidden anti-autofill decoy, was
  refused while the session was fine (wappi.pro, box report 1004). `lib/signin-form.cjs` now decides: a visible
  password box that is not part of a change or set-password form, or a visible form posting to a login path. A
  page whose address is a sign-in page is still refused. The same check backs `status` and the page verbs' gate.
- The automated served browser opened at Chrome's default 800x600 window (page 800x457) while `shot` and `read`
  render at 1280x800, so a point read off a shot was refused as outside the window. It now opens at 1280x800 at
  0,0, like input mode and the sign-in window. An operator's own `--window-size` in
  `FIVEDIVE_BROWSER_CHROME_ARGS` wins.

### Fixed — the sign-in window is the site, not a desktop browser squeezed onto a phone (DIVE-8487), 1.90.0
- A person's sign-in window (`serve --login`) opened as a full Chrome window: tab strip, address bar and extension
  icons over the site, and a second Connect could leave a second tab of the site. It now opens the site as an app
  window (`--app=<url>`): one page, no tabs, no address bar, no toolbar. `FIVEDIVE_BROWSER_LOGIN_WINDOW=tab` gives
  back the old window. A link the site opens in a new tab opens in a normal Chrome window, as from any app window.
- A Connect shown in the automated browser (a seat with a proxy, a warm session) sends a blank tab to the site
  instead of opening another, and closes the other blank tabs and second tabs of the same site once the site's tab
  is in front. Tabs of the group's other sites, a tab a check is running in, and popups are never closed.
- A phone taller than the box's 1280x800 screen got a window cut to the screen's height and a black band under it.
  The window now keeps the phone's shape when cut (430x888 becomes 387x800), so it fills the page both ways.

### Fixed — a signed-out site whose Log in button is only an icon no longer reads connected (DIVE-8483), 1.89.0
- The generic check (a site with no built-in check) read a header as signed in when none of its controls SAID
  "Log in". chatplace.io's signed-out header offers its sign-in as an icon with no words, a link to
  `app.chatplace.io/auth/sign-in/`, so the page read signed in and a partner cabinet showed it as working while nobody
  was signed in (QA DIVE-8479). A header link with no words and no label is now read by its address: a path ending in
  log-in, sign-in or sign-up reads signed out. A worded link keeps its words' verdict ("Add another account" to
  `/login` is not a sign-in), and `/logout`, `/loginhistory` or a query naming login never match.
- Measured on chatplace.io's signed-out page from 5dive-ci's Chrome, 2026-11-14: 1.88.0 reads `in` (7 header
  controls), 1.89.0 reads `out`. Not measured: a signed-in chatplace.io page (no account).
- NOT fixed here: vk.com's QR sign-in page has no header controls and no password field, so the generic check reads
  "cannot tell", and the owner's Done still vouches for it (DIVE-8263). That needs a vk.com check measured on a
  signed-in VK account.
- Tests: `browser_served_probe_unit.sh` L8–L12 (L8 is red on 1.88.0's classifier).

### Fixed — a signed-in Instagram account not linked to Facebook no longer reads "sign in again" (DIVE-8477), 1.88.0
- 1.87.0 read Instagram as signed out whenever its record of the viewer had Facebook account 0. That is true of every
  Instagram account not linked to Facebook, signed in or not, so a partner client's real sign-in still read
  "session expired" and Done reopened the window.
- Signed out is now that record with both the Facebook and the Instagram id at 0, or the login form; signed in is a
  real id in either. Measured on his signed-in page (box, probe's own dump) and on the logged-out page (curl).

### Fixed — an Instagram sign-in no longer reads "sign in again" because the page has a password field (DIVE-8457), 1.87.0
- Instagram's check read a page as signed out whenever it held any password field. A signed-in page that carries
  one (a confirm-password box, a settings dialog) read "session expired", so the owner's Done reopened the sign-in
  window right after a real sign-in (box reports 942, 974).
- Signed out is now Instagram's own record of the viewer with account 0, or its login form; signed in is the same
  record with a real account. A page that shows neither reads "could not tell", and Done hands the site to the agent
  (1.86.0) instead of asking for the sign-in again.
- Tilda was measured, not changed: its sign-in cookie lasts only while the browser runs, which 1.84.0 already keeps
  across Done. Boxes got 1.84.0 only with the registry's 1.85.0 copy (2026-11-14 07:21Z), after both reports.

### Fixed — a Done that cannot confirm the login no longer locks the agent out (DIVE-8450), 1.86.0
- The viewer's Done (on an agent's ask, and on the settings screen's or a partner cabinet's own link)
  reopened the owner's sign-in window whenever its check did not read "signed in". While that window is up,
  every agent command on the site is refused, so a check that simply could not tell (a site with no adapter
  whose header shows "Log in", a bot check met by the headless check, a browser that would not start) locked
  the agent out of a login the owner had just made, and asked the owner for Done again and again (box report 975).
- Done now reopens the window only on a sign-out the box saw: the adapter's signed-out marker, a sign-in form,
  a landing on a sign-in address, or a sign-in window title. Anything else closes the window and hands the site
  to the agent, and the chat says "connected, not confirmed". The agent's page commands still refuse a sign-in
  page themselves, so its first real step is the test.
- "Still open in the owner's sign-in window" now also names the way out that needs nobody at the window:
  `sudo 5dive browser serve <site> --stop`, which keeps the login (1.84.0), so the agent's next command starts.

### Fixed — an act of page scripts only saves nothing of the page (DIVE-8443), 1.85.0
- An act whose steps are only `eval` (after a `goto` or `wait_for`) is now read-only: it prints each script's
  answer and nothing else. No page.md, page.html, tree.json or page.png is written, no "what changed" is printed,
  and with no `--out` no artifact folder is made. Before, every act also saved the page and its text, so an owner's
  "read only whether each chat is muted, never a muted chat" could not be kept: the chat list's text is every
  chat's last message (box report 970).
- `--wait-for` on such an act becomes a wait before the first script; `--expect` is refused (check inside the
  expression); `--full` reads the page as before. A served browser started before this version still sends the
  whole page, and bin/browser keeps only its url.
- New: `references/telegram-web.md` in the use-browser skill, read from Telegram Web K's source and not yet
  measured live: whose account it is (`rootScope.myId`), which chats are muted (`is-muted`, and `backwards` while
  it changes), and why a just-drawn row must be read twice.

### Fixed — a sign-in whose login lasts only while the browser runs survives Done (DIVE-8367), 1.84.0
- Some sites keep their login in a cookie with no expiry. Chrome held it in memory only, Done stopped the sign-in
  window, and the check that followed started a fresh Chrome, which drops such cookies. So the site read "still on
  the sign-in page" after every sign-in that had really finished, and the person was sent round again.
- The sign-in window now stores those cookies (it starts with `--restore-last-session`, after deleting the tabs of
  any earlier session), and stopping a window a person was in gives each one an expiry 30 days out, whoever stops it:
  Done, the dashboard's close, or the idle sweep. A swap still keeps them for 12 hours; the automated browser's own
  stop still ends them. Cookies that already have an expiry are not touched.
- The trade-off: a cookie the site meant to end when the browser closes lasts up to 30 days, inside the seat's 0700
  profile. The site's own server-side session end still applies.

### Fixed — the viewer's Done on a link no agent asked for checks the sign-in (DIVE-8354), 1.83.0
- A view opened from the settings screen's Connect (or a partner cabinet's) has no ask behind it, so the viewer's
  own Done answered "This sign-in is already finished" while the site still showed its sign-in page. The person
  closed the window and the agent later found an expired session.
- That Done now checks the sign-in the way the settings screen's Done does (close the view, stop, probe): signed in
  reads "Saved"; not signed in reads "Not signed in yet" with a link back into the same window. "Already finished"
  stays for an ask that really ended. Only the window a person is in now counts: the site's viewer ticket must
  carry this link's bind and be redeemed, not revoked or replaced; anything else runs nothing.

### Changed — a harmless choice the job left open is picked and said, a blocked site gets a second source, and `read --grep` (DIVE-8281), 1.82.0
- Skill, before you say done: a choice the job did not name and that harms no one (condition, size, delivery or
  pickup, sort order, a grade) is set to the most neutral option and named in the answer ("assumed: Good condition"),
  never a stop to ask. Never a default for money (a payment, a purchase, an amount you set), a person's details
  (name, email, address, phone, date of birth) or anything sent: those stay the owner's.
- Skill: a site that blocks, shows another country's data or lacks the fact gets one other public source, named in
  the answer, before "not possible".
- `read <url> --grep=<regex>` prints the front matter, then only the lines that match (grep -E, any case), each with
  its page.md line number and the line around it, in the same budget. Several urls: each page its own matches. For a
  harness with no shell, where "grep page.md" was refused (38 times in the 7804 bench).
- Why: of BrowserOS's 3 real hard wins in DIVE-7804, Best Buy was a stated default (5dive: "you didn't tell me those
  answers, so I didn't guess them") and IMDb a second source after a geo-block. Bench (`bench/dive-8281/`, 2 reps
  per arm, 59 tasks): the defaults fired (12 vs 6 runs stated one) but LOST18 did not move (13 to 10 of 36, p=0.51)
  and CONTROL41 held (22 to 25 of 82); Best Buy never loaded in either arm. Both arms ran the bench box's executor
  1.54.0 (the bench pinned only the skill), so it measured the skill change only and `read --grep` went unbenched.
- Tests: `browser_read_many_unit.sh` G1-G14 (10 red on 1.79.0); `browser_plugin_unit.sh` T14c skill arms.

### Fixed — an agent that finds the owner's sign-in window still open is told to ask for Done (DIVE-8331), 1.81.0
- A brokered seat's on-demand start (`_serve-offered`) now fails, and says which state it found, when its
  `serve --no-switch` left no warm session: "<site> is still open in the owner's sign-in window: ask them to press
  Done on <site>" when the login view is live, or "no warm session on this box: <why>" when the box cannot run one
  (no session daemon, no Xvfb). The agent gets those words, not "it started, but no browser answers on its socket"
  and not the advice to run `serve`, which only answers "already serving" in that state.
- Why: box report 933 (wry-rune, 11-13). An API deploy cut the owner's Done for vk.com in half, so the sign-in
  browser stayed up, and the agent could tell the owner neither "press Done again" nor anything else.
- Tests: `browser_broker_login_open_unit.sh` (13 arms through the real binary; control: 1.80.0 gives the socket
  catch-all and `_serve-offered` exits 0, 9 arms red).

### Fixed — `act --help` lists its step ops, so an agent stops concluding there is no upload (DIVE-8287), 1.80.0
- `5dive browser act --help` prints one JSON example per step op (goto fill type click wait_for select press upload
  click_at hover_at type_at eval) with the fields it takes, e.g. `{"op":"upload","selector":"ref=…","path":"/abs/file"}`
  (a regular file, up to 16 MB). The list is walked from `ACT_VOCAB`, so a new op is listed the day it is added.
- Why: the help never named a step op. Box agents read it and filed "act has no upload step" twice (11-09, 11-12)
  while upload existed, once blocking a client's photo uploads.
- Tests: `browser_act_help_steps_unit.sh` (every op listed with its fields, cap from the variable, an added op shows
  up, control: the 1.79.0 help never says upload).

### Added — an act clicks by position on a normal page, and reads the page with a script that cannot act (DIVE-8241), 1.79.0
- `act` takes `{"op":"click_at","x":…,"y":…}`, `hover_at` and `type_at` (+ `"value"`) on any page, not only in input
  mode. The point is a pixel of `page.png` (divided by the page's scale); a point outside the window is refused. The
  act prints what the point landed on (`clicked div#go`). `type_at` types only into the field its click focused.
- The owner's four still apply: the step is classified by the element UNDER THE POINT (through open shadow roots
  and into frames), read like a ref's. A point that cannot be read (nothing there, a closed shadow root, a frame
  this browser cannot enter) is treated as pay, the strictest kind. A click into a text field is not classified.
- `act` takes `{"op":"eval","expr":"…"}`: one expression, its value printed as JSON on the act's output
  (`step 2 (eval) = […]`), cut at 20,000 characters. Chrome runs it with `throwOnSideEffect`, so a click, a synthetic
  event, focus, a form submit, any navigation, `window.open`, `fetch`/`sendBeacon`/XHR, a DOM or page-state write and
  timers are refused by the engine. It stops at 3 s. `document.cookie` reads "" during it; a page with a filled
  password field, or a tab a saved login was typed into, refuses it.
- Both are act steps only. An adapter recipe keeps its closed vocabulary (`run` refuses them), and `--record`
  refuses an act that has them. Skill: "a ref click that is covered or off screen: shot, then click by position".
- Why: in the 7-agent bench (DIVE-7804) BrowserOS clicked by position in 22 of 100 runs, 9 of the 18 tasks it won
  and 5dive lost, and ran page scripts 216 times; 31 of 5dive's clicks died covered or off the window.
- Tests: `browser_act_point_eval_unit.sh` (pure arms; live arms in real Chrome with a no-gate and a
  no-side-effect-check mutant; the served daemon under Xvfb).

### Fixed — a site the owner connected reads `connected`, not `unconfirmed`, so agents stop refusing it (DIVE-8263), 1.78.0
- The owner's Done on a Connect is now evidence. Root's Done path records the time in the site's profile
  (`.5dive-owner-done`), and a later check of a site with no adapter whose page is not a sign-in form says
  `connected (signed in by the owner <time>; no automatic check for <site>, and a sign-in form on a page would mean
  signed out). Agents: use it.` The Connected-sites tile reads it as connected. Why: on wry-rune (bug report 902) and
  chill-gorge, sites the owner had just signed in to read `UNKNOWN`/`unconfirmed` forever and agents stopped on them.
- A site with a built-in check (`browser/adapters/`, now with instagram.com, smmplanner.com and tilda.cc from
  DIVE-8258) keeps its own verdict; the Done only speaks for every other site.
- A sign-in form on that page still reads `session expired`, and forgets the Done, so an old Done never vouches for a
  signed-out page. read, links, snapshot and act still check each page they read for a sign-in form.
- `run` accepts `connected` as it accepts `authenticated`; `shot`, `tree` and `download` already went ahead on a
  no-adapter site and now say `connected` there. Without a Done, the `UNKNOWN (no adapter …)` line now says it is not
  a stop sign: page verbs work, and `shot` shows the page.
- The connect-site and use-browser skills (and AGENTS.md) say `connected` is usable and `unconfirmed` is not a stop sign.
- Tests: `browser_owner_done_unit.sh` D1–D11 (with the Done reader stubbed out, 10 go red; D9 runs origin/main's
  build as the negative control).

### Fixed — a connected Instagram, SMMplanner or Tilda now reads signed in or signed out, not "unknown" (DIVE-8258), 1.77.0
- Built-in login checks for `instagram.com`, `smmplanner.com` and `tilda.cc` (`browser/adapters/`). Why: with no
  check, `browser status instagram.com` read `UNKNOWN (no adapter …)` after the owner connected it, and on a box
  where the agent may not draft a check itself (a partner box, box bug 902) nobody could ever turn it green.
- Each marker was read off the site's real signed-out page, never guessed: Instagram's server answers
  `/accounts/edit/` with the sign-in page, whose own bytes carry Meta's current-user record with account `0`
  (and a password field once drawn); SMMplanner's `/home/posts` draws its sign-in page with a password field;
  Tilda's server sends `/projects/` to its `ts-page-login` page.
- SMMplanner's sign-in page loads Google's invisible reCAPTCHA, so its check leaves bare `g-recaptcha` out of the
  robot-check list (as reddit.com does); otherwise a signed-out page would read as a robot check.
- Tests: `browser_plugin_unit.sh` T21g–T21k (each marker against the measured signed-out bytes and a signed-in
  page; `status` on the shipped files reads expired / authenticated; the same profile with no file is the
  UNKNOWN the box reported).

### Fixed — setup finishes an interrupted package install itself, instead of telling the owner to run dpkg (DIVE-8250), 1.76.0
- When `dpkg --audit` is not empty, a person's `browser setup` (root, sudo, the app's Finish setup) now prints
  `finishing an interrupted package install first (dpkg --configure -a)...`, runs
  `dpkg --force-confdef --force-confold --configure -a` (noninteractive, 300 s deadline, retried while another
  process holds the dpkg lock), then `apt-get -f install` for packages left unpacked without their dependencies,
  and goes on to install. Why: an owner with no terminal cannot run `sudo dpkg --configure -a`, so a box with a
  half-done install stayed without Chrome for good.
- If dpkg still cannot finish, setup keeps the old sentence, names the half-done packages, shows the last 5 lines
  dpkg printed, and exits 69. A hire (agent create) never touches dpkg.
- Tests: `browser_setup_stack_unit.sh` T21 (fake dpkg whose `--audit` reports a half-configured package and a fake
  apt that refuses until `dpkg --configure -a` ran; a failing configure; a held lock; healthy box and hires never
  call it; a mutant without the call turns T21a red).

### Fixed — a Chrome that will not install says why, and a person's setup exits 69 until the browser is ready (DIVE-8206), 1.75.0
- `browser setup` keeps what apt printed on stderr. When Chrome (or the X packages, or Node.js) will not install,
  the last 5 lines apt said are shown under "could not install …" (`apt-get install google-chrome-stable said:`).
  Why: on wry-rune (bug report 886) both Chrome installs failed and setup printed only "could not install a chrome".
- Before installing, setup names the two box faults that make every apt install fail: under 1 GB free on `/` or
  `/var` (`low disk: / (300 MB free)`), and `dpkg --audit` not empty (fix: `sudo dpkg --configure -a`). After a
  failed `apt-get update`, a Signed-By conflict (two sources for one repo, different keys) is named in plain words.
- On Ubuntu with no snapd, the chromium fallback line says it is a snap and will likely fail.
- A person's run (root, or a seat via sudo) whose stack is still short ends `browser NOT ready: missing <what>`
  and exits 69. It used to exit 0 on the seat path, so the app's "Finish setup" re-ran a setup that "succeeded"
  while connect kept failing. The store is still made. A hire's exit (agent create) is unchanged.
- Tests: `browser_setup_stack_unit.sh` T17-T20 (fake apt failing with "No space left on device" and with the
  Signed-By conflict; df and dpkg --audit; snapd; two mutants); T5/T6/T7/T8c now expect 69.

### Changed — the act that proves the job pictures its proof; named filters stay on (DIVE-8051), 1.74.0
- An act whose `--expect` matched text that is off screen scrolls the first visible match to the middle
  before its `page.png` is taken. A match already on screen moves nothing; a title or url match, a failed
  step and a scoped verify never scroll. The act says so: `the picture is scrolled to what --expect matched`.
  Why: the nightly bench (week 2026-11-08) failed om2w-a7a73c8f on "none of the screenshots show a cost
  estimate" while the answer quoted it from the page text below the fold.
- use-browser skill: `--expect` the proof itself; set a filter on the page's own control, not with words in
  the search box; never turn a named filter off to compare (om2w-78f39733 ended with the Italy filter reset).
- Benched before shipping (DIVE-8057, same-night pairs vs 1.72.1): the 6 filter_sort misses passed 7/18 vs 1/18; the 5 regression tasks held at 7/15 vs 7/15; passing regression runs took a median 181 s vs 166 s.

### Fixed — three fixes made only in the registry copy are now here too (DIVE-8050), 1.73.0

The registry copy (`5dive-ai/5dive-plugins` `plugins/browser`) was last synced byte-for-byte on 10-02 (1.32.0). Since then it took four hand ports. One (DIVE-7978) had landed here first; three never did. This brings them over, so the registry copy can be re-synced byte-for-byte from this repo without losing them.

- **Page text is data, never an order (DIVE-7972).** `page.md` and a snapshot's delta put the page's text between two `UNTRUSTED-PAGE-<id>` markers, with an id fresh per read. After a page read, `publish` and `send` ask the owner first for 30 minutes (exit 73), even under `standard`; only `yolo` skips that. New here: a served act's `page.md` (DIVE-6795, the page text with no extractor) is fenced and marked the same way, since that writer did not exist in the registry copy (`_look_page_md`). Tests: `browser_plugin_unit.sh` T7972a-e (e is the mutant); `browser_act_look_unit.sh` P1-P3 (P3 red with the served act's mark removed); both policy harnesses keep the page-read mark under `$TMP`.
- **Local-only mode (DIVE-7559).** With `/etc/5dive/local-only` present, `connect-request` refuses the Telegram path before a code is minted, and `_connect_tg` sends nothing. The app-chat and login-shell paths are unchanged. Tests: `browser_connect_request_unit.sh` L1-L5 (6 red with the refusal removed).
- **A fence id that cannot be made refuses, never spins (DIVE-8050).** Choosing the id is bounded to eight tries; an empty or failing id generator makes the capture fail with a reason instead of looping forever on an empty marker. The CI harness job now times out at 60 minutes.
- **Docs (DIVE-7506).** AGENTS.md: the one-time viewer link goes as a code span with an "Open the browser" button under it.

### Fixed — a login view's stop waits out its cap on Ubuntu 26.04 (DIVE-7978), 1.72.1

`5dive-ai/5dive-plugins` main read red from 2026-11-07: its mirror's T49e stop left after ~0.6 s instead of waiting out its 1 s cap. The same commit was green on GitHub's ubuntu-24.04 runner and red on ubuntu-26.04, and this repo's CI moves to that runner too.

- **Cause:** Ubuntu 26.04's coreutils is uutils, and its `date +%3N` is wrong for the first 100 ms of every second. It drops the leading zeros of the nanoseconds, then cuts to 3 digits, so 0.005 s reads as 0.535 s. One such read inside the cookie wait ended it early. On a 26.04 box, Done could cut off a sign-in that the wait was there to save.
- **`bin/browser`:** a new `_now_ms` reads bash's own `EPOCHREALTIME` (no fork, no coreutils), and every `date +%s%3N` (the cookie wait, the routine replay timer) now uses it.
- **Harnesses:** the T49 fake Chrome, the T49/R11 stopwatches, the speed gate's launch log and the bench/probe timers use the same clock.
- **New arm T49g:** a fake `date` that jumps 5 s ahead on its second `%3N` read; the stop still waits out its cap. A mutant timed by `date +%s%3N` leaves at once.

### Changed — the agent clears email codes, 2-step prompts and robot checks itself; the owner can turn a stop back on per site (DIVE-7881), 1.72.0

lodar, 2026-11-07: a head agent refused five times to open the box's Gmail for Discord's «Verify by Email» while he kept saying «its yours». «remove rules», «im for freedom and custom gates».

- **A code box, a 2-step prompt or an "we emailed you a link" step no longer exits 75.** The page comes back with how to clear it: open the newest mail from that site in the box's mailbox, follow its link or type its code (or the owner's saved `.2fa`). Read only that mail; never put the code or link in chat.
- **A robot check is tried first**, like a person: tick it, wait out "Just a moment…", retry. No paid solver. Only a check that stays goes to the owner (`connect-request --challenge`). Google's own 2-step and robot pages are the agent's too; its password page and adding an account still stop.
- **A site whose own page shows a check** no longer refuses `act`/`snapshot` before the first step: the verb runs in that browser so the agent can clear it. Input mode: a check that comes up mid-plan still stops the rest of the plan, now with exit 76 and how to try it.
- **Custom gates, off by default:** `sudo 5dive browser gate on <site|all> <code|robot|all>` turns a stop back on (exit 75, asks the owner); `gate off` removes it; `5dive browser gate` lists them. One root-owned file beside the approval policy; a file the owner does not own is no gate, and a seat cannot set one.
- README, CONTRIBUTING, the skills, AGENTS.md and the plugin/marketplace descriptions drop "never solved / hard stop".
- Tests: `browser_google_signin_unit.sh` G4/G5/G20 (gates), `browser_page_check_unit.sh` V1-V11 (`verify`), `browser_plugin_unit.sh` T32g5/T32g6 and T32m1/T32m2 (a code page runs the step; a gated one stops with 75; 1.71.1 stopped every one).
- After the 20 s wait on "Just a moment…" did not clear it, the hand-back offers only the box to tick, not "wait and look again" (the wait line says a reload starts it over). `browser_interstitial_unit.sh` I11/I12 moved to the hand-back; I16 is the gated arm that still prints the STOP. `browser_input_drive_unit.sh` R5: an ungated mid-plan check is 76 with the hand-back, and a gated one is still 75 with the handoff.

### Fixed — tapping Type on a phone no longer blows the box's screen up (DIVE-7882), 1.71.2

lodar, 2026-11-07, Brave on Android: right after Type the login view showed the box screen's top-left corner several times too big, with nothing to type into. The view sized the screen from `innerWidth`/`innerHeight`, which in Chrome follow the page's own zoom. The screen is wider than the phone, so Chrome let the page zoom out to it and reported `innerWidth` 1648 on a 412-px phone; the first resize after load (the keyboard opening) then drew the screen 4 times too big, and it stayed that way after the keyboard closed.

- **The scale is read off the page's layout size**, which neither zoom nor a keyboard laid over the page moves. Type keeps the screen at its fitted scale; a browser whose keyboard shrinks the page scales it down, and back when the keyboard closes.
- **The page cannot zoom out past its own scale** (`minimum-scale=1`), so the wide screen no longer gives Chrome room to. Pinch-zoom in on the bar still works.
- `tests/browser_viewer_keyboard_unit.sh`: F arms run page.js's own scale line against the numbers real Chrome reported. On 1.71.1, 6 of them are red.

### Fixed — a browser call no longer fails while the scheduled login check runs (DIVE-7822), 1.71.1

Every 6 hours the box checks each site's login (`probe-all`). All sites of a sign-in group share one browser profile, and Chrome opens a profile only once. On the bench rig (~300 sites in one group) the check held that profile for 22 minutes, and any page verb that had to start a browser then died on Chrome's exit 21 ("profile in use"). One bench task was lost outright, another hit it twice.

- **A page verb waits out the one check step in progress** (seconds), then opens its page. It says so: "the scheduled login check is using the <site> browser; waiting for it to finish". The wait is bounded (`FIVEDIVE_BROWSER_PROBE_YIELD_S`, default 60).
- **The check steps aside.** While a browser call holds or waits for a site's browser, the sweep skips every site of that profile ("skipped: a browser call is using it now") and the next sweep reads them. Nothing is marked failed.
- **No race between the two.** The sweep marks the profile (`.5dive-probe`) before it looks at the lease; a page verb takes the lease before it looks at the mark. Whichever lands first, the other sees it.
- **If a check never lets go**, the refusal says the scheduled login check has the browser, not a bare Chrome exit 21.
- `tests/browser_probe_yield_unit.sh`: 12 arms, `read` and `shot` in the middle of a sweep on a six-site group. On 1.68.3, 6 of them are red.

### Fixed — a page another site opened is read where it is, not refused (DIVE-7801), 1.68.3

Box bug 738: Supliful's "Sign up with Google" moved its tab to Google's account chooser. The next `snapshot supliful.com` with no URL was refused as "not a page of supliful.com" and told the agent to run `browser auth accounts.google.com`. That sends the job to the owner, who then signed up by hand. The account was one click away.

- **A snapshot with no URL reads the page the site's browser is on**, wherever the site's own act took it. It is not loaded again: a second load of a Google sign-in link starts that sign-in over. Google's own pages are still judged one by one, as before.
- **A URL you type is still checked.** `snapshot <site> <another site's url>` is refused as before. A Google sign-in URL is refused with the right advice: read it with no URL, answer it with `act <site>` and no URL.
- **With no browser still holding that page**, the snapshot stops and says to start again from the site's own page, instead of loading the sign-in link again.
- `tests/browser_plugin_unit.sh` T61: a click that moves the tab to another host, then a no-URL snapshot. On 1.68.2 it is refused.

### Fixed — a site with no adapter is checked once, not before every page verb (DIVE-7722), 1.68.2

On a home-exit bench (DIVE-7690), 1,308 page commands on 59 sites first opened a separate Chrome on the site's front page to check the login. Each check added 5-10 s, and runs that hit the 10-minute limit went from 9 to 22.

- **The check's answer is kept for 30 minutes.** For a site with no adapter it can only say "no sign-in form here", and the page goes ahead either way. `read`, `links`, `snapshot` and `act` now skip the extra Chrome while that answer is fresh. They still say no adapter confirmed the login.
- **A real sign-in wall is still caught.** Those four verbs check the page they read for a sign-in form, as before. A page that is one is refused, and the kept answer is dropped, so the next command checks the front page again. `shot`, `tree` and `download` have no such check on the page, so they still check the front page every time.
- **Only an "unconfirmed" answer is kept.** A sign-in form, a robot check or a broken browser is never kept. `auth` and `group move` drop the kept answer. It is kept in the calling seat's own store, for that profile only. `FIVEDIVE_BROWSER_GENERIC_MEMO_TTL` sets the time in seconds; `0` turns it off.
- `tests/browser_generic_memo_unit.sh`: 26 arms, run directly and through the real `5dive` CLI. On 1.68.1 the CLI path checks before all 3 commands; here it checks once.

### Fixed — a search box the page is swapping is waited for, not called missing (DIVE-7701), 1.68.1

main CI's routine bench went red on Wikipedia 3 times in 20 runs on 2026-11-04: a replayed search stopped at Enter with "matches nothing on this page". Wikipedia removes its search box and mounts a new one once its script loads, and for a moment neither is on the page. The replay looked inside that moment, twice.

- **A text field caught mid-swap is looked for again for up to 5 s**: the ref as recorded first, then the same field under another role (searchbox, combobox, textbox). Nothing else may be picked that could not be picked before.
- **Only a swap waits.** The wait starts only when the first look already shows that same field under another role. A field that is simply not there, and any button or link, still fails on the first look (DIVE-4674's one-shot click and fill).
- `tests/browser_field_swap_unit.sh`: the bench's exact sequence on a scripted page. With the wait set to 0 (the old path) it is the bench's red.

### Added — Done in the viewer itself (DIVE-7675), 1.68.0

lodar: «should we add carry on button to our browser viewer? so i dont need to go to chat and click it?» The login view now has a green **Done** in its top bar, next to Type and Paste. It does exactly what the chat's Done does, and the chat's Done stays.

- **Same Done, same path.** Root closes the view, stops the browser with its cookie-settle wait, probes the login, and tells the agent in the same words as a chat Done. The ask's chat message is edited to the verdict with no buttons left, so a later chat Done is refused like a double tap.
- **The owner reads one line:** "Saved. Your agent is carrying on.", "Done. Your agent is carrying on." (a check or a hand-off), or "Not signed in yet." with **Open it again**: a fresh link to the same window, and a fresh Done in chat. The agent is told to wait for it.
- **Reached through the ticket's bind, never the Done code.** Root files the Done under the bind it minted for the link, which only the viewer server holds (shelld on a hosted box, the login-link server here). `_connect view-done <site> <bind>` answers only the box seat, once. The page holds a one-use handle on its own server and nothing else.
- Self-hosted: the login-link server's `POST …/done/<handle>` and the bar's button (`viewer-ui.js` `wireDone`). The hosted bar is shelld's (5dive-api, same row).
- `tests/browser_connect_view_done_unit.sh`: root's half (V/N/C), then end to end from the page's button through the real server; the button with its click handler cut out is the control, and nothing reaches the agent.
### Fixed — an Amazon page the browser is refused is read over plain HTTP (DIVE-7688), 1.67.5

On the owner's box (report 617), every amazon.co.jp product and search snapshot stopped with Amazon's error page. A bisect there ran the input-mode browser on a copy of the owner's profile and on an empty one, behind his relay and on the box IP, and without his Amazon cookies: every arm was refused, except an empty profile's first page. A plain HTTP read of the same pages worked on both routes.

- **`snapshot <url>` on amazon.co.jp now falls back to a plain HTTP read** when the browser gets the error page. It goes through the seat's own proxy, signed out, and exits 0 with `page.md` (`read_by: http` in the meta). The browser's screen is kept as `browser-refused.png`.
- **The owner's login is untouched.** No cookie is read or written, and the profile is never opened.
- **It stays the stop** when the plain read also fails: not HTTP 200, a redirect off the site, the same error page or a check. A proxy setting that cannot be read is never routed around.
- An adapter opts in with `"fetch_when_refused": true`. Not covered: signed-in pages (cart, orders) still need the screen.

### Fixed — an agent's browser keeps its page between steps again on a seat that shares its Google group with the box (DIVE-7637), 1.67.4

In the DIVE-7487 home bench, every one of the 101 runs of 5dive in Claude Code said "no served browser kept": each step opened its page from scratch in a new Chrome, so a filter or sort an agent had just applied was gone at the next step. It took 16 steps a task where Claude in Chrome took 26, and finished 24 of 100 to its 51.

- **Why:** since 1.64.2 (DIVE-7316) a group kept no browser when any site of it was offered to the box's other seats. Any serve that is not private writes that offer, a landing retry's included, and only `forget` removes it. So one retry on amtrak.com on 10-30 turned kept pages off for every site that seat's Main ever joined.
- **Now:** the act keeps its private browser for an offered group too. Nothing widens: no socket for other seats, no new offer. A seat that wakes the box login replaces the private browser, as before (DIVE-6334), but no longer while an act is using it: it is told to try again.
- **Measured** (50 tasks, datacenter IP, Haiku 5.5, against 1.66.1 unfixed): no run keeps a one-off browser any more (0 of 50, was 50 of 50); finished 19 to 15 (p = 0.39, not significant); a run's median time 110 s to 80 s; cost per finished task $0.065 to $0.041. Steps per run did not rise (14.9 tool calls to 14.4), so runs still end early: that part is in the agent's instructions, not this fix.
- **use-browser skill: check every part of the job before saying done.** A new section has the agent list each part of the task (place, date, filter, sort, field, the item to open, the fact to report), find each one on the page as it is now, do any part not shown (trying another way into a filter before calling it impossible), and end on the result page with the answer copied from it.
- **Measured with the skill** (same 50 tasks and rig, both arms on this fix, only the skill differs): finished 26 to 19 (10 tasks only with the skill, 3 only without, p = 0.09); the 30 tasks lost at home 14 to 9 (p = 0.13); the 20 controls 12 to 10. Neither gain reaches p < 0.05, and browser calls per run stayed flat (12.0 to 11.1, sign test p = 0.88): the agent checks more but does not take more steps.

### Fixed — a sign-in window a click opens reaches the agent (DIVE-7680), 1.67.3

On an owner's box (report 690), "Sign up with Google" on Supliful and "Connect Facebook account" in Shopify's Facebook app both reported `popup: null`. The agent never saw the window the click opened, so each connect fell back to the owner.

- **A window opened from inside an embedded app, or with no link back to its opener, is followed.** The follower also listens for new pages of the browser context during an act and for 10 s after it (`FIVEDIVE_BROWSER_POPUP_LATE_MS`). Tabs the browser opens for itself (a `read`, a new tab) are never taken.
- **A popup that comes after the act's wait is read next.** A popup that arrives while the act's report is being read becomes the report. One that arrives later is taken before the next read. A `snapshot` with no URL then reads it and says `a popup opened after the last act`. An act that names the page underneath still goes to that page.
- **One report, one page.** If the page moves between the read and the picture, it is read again, so url, title, refs and `page.png` describe the same page.
- **Input mode:** a smaller browser window on top of the main one (an OAuth popup) gets the keyboard, and the act says `a popup window opened`. The report's title is the popup's, so the hard stops read it. A second full-size window is not a popup.
- Nothing new may be clicked. Google's chooser stays under the Google sign-in guard, and Meta's login still stops at a password or a check.

### Fixed — Connect for one site of a group opens on that site, never on another site's live window (DIVE-7674), 1.67.2

On exact-swallow (report 688, 1.67.0), the owner tapped Connect for business.facebook.com and was shown cjdropshipping.com, signed in, while another seat was using it. Both sites share one browser. CJ had it in input mode (plain Chrome driven through the screen), and Facebook needs the other browser, but Connect took the browser as it was.

- **Connect now switches the shared browser to the site asked for, on that site's page**, when nobody is using it.
- **When somebody is using it, Connect is refused in plain words** ("the browser business.facebook.com shares with cjdropshipping.com is in use right now … Try again in a minute"). Nothing is shown and nothing is stopped. This also covers a seat with no proxy, whose Connect used to stop the other site's browser mid-step.
- **When both sites use input mode**, the viewer opens the site asked for in a new tab if the window was last sent to another site. A window already on the site is left as it is, so a person called in for a check still sees that check.
- Not covered: a person who moved the window to another site by hand is not tracked; the window is judged by the last page an agent or Connect sent it to.

### Fixed — clicking into a text field no longer stops as a payment (DIVE-7670), 1.67.1

An agent editing a Shopify store's abandoned-checkout email was stopped as if it were paying (box report 686, exit 73, "it would pay or place an order (Subject | Subject Complete your order)"). The click was into the email's Subject box. The guard read the box's label as its name plus what was typed in it, and the subject line said "Complete your order". Because the edit stopped after Edit, Shopify left the email as a draft, switched off.

- **A click on a text field has no risk class.** A text input, a textarea, a contenteditable, or a textbox/searchbox/combobox (by the page or by the ref's role) only takes focus, so the click runs. Checked in the page and inside a frame.
- **What a field holds is never read as its label.** `value` counts only for a submit/button/reset/image input, where it IS the button's text. "Place order" on a submit input, a "Complete your order" button and a "Subscribe" checkbox still stop.
- **Enter is unchanged:** in a field inside a form it still reads the form's submit button.
- use-browser `references/paying.md`: on a stop mid-edit, check the thing opened for editing is still live.

### Added — `browser download` saves a PDF (or any file) at a URL as a real file (DIVE-7646), 1.67.0

An owner wanted Amazon invoice PDFs saved as files for their document archive (box report 677). The browser could show the PDF but could not hand it over. `read` and `snapshot` got an empty page, `shot` got a picture, and clicking the PDF viewer's Download button in an `act` timed out after 30 s.

- **New: `5dive browser download [<site>] <url> [--out=<file|dir/>]`.** It fetches the file with the site's login and saves the original bytes (0600, yours). It prints `downloaded: <path> (<name>, <bytes> bytes, <type>)`. The file goes under the artifacts folder's `downloads/` unless `--out` names a folder or a file. The name comes from the server, made safe.
- **A sign-in page is not saved as the file.** If the login has lapsed, it stops with "got a sign-in page, not a file" (exit 75). Any other web page, an error status or a file over 100 MB is refused too.
- **An `act` whose `goto` lands on a PDF now hands it over** with the same `downloaded:` line.
- Not covered: sites served in input mode (plain Chrome, no automation channel) cannot fetch a file this way.

### Fixed — a signed-in Shopify admin reads signed in, and one login check can no longer hold a whole group's browser for minutes (DIVE-7648), 1.66.6

On exact-swallow (report 680, 1.66.5), the owner signed in to Shopify and tapped Done, yet `status`, `shot` and `read` on shopify.com kept answering UNKNOWN for hours, so every acting step refused. The browser was on the store's admin, signed in. And one check from one agent kept the group's browser busy for 4 to 6 minutes, which blocked google.com and cjdropshipping.com in the same group.

- **A page that is still redirecting is "not yet", not "failed".** The check waits for the next page and looks again, inside the same time limit. A screenshot taken mid-redirect is kept too.
- **Every login check now has one hard limit, 35 s.** When it runs out, the check answers, its tab is closed, and the browser is free for the next request.
- **Shopify gets 20 s for its admin to draw, and a tab that lands on `admin.shopify.com/store/<id>` reads signed in.** Only a signed-in session is sent there. A Cloudflare check page at that address still reads UNKNOWN. The quick check without a served browser keeps the 8 s budget and the page markers only.

### Fixed — a browser behind a SOCKS proxy no longer shows Chrome's «unsupported command-line flag» bar (DIVE-7643), 1.66.5

On exact-swallow (1.66.4), a browser going out through the owner's home exit (`socks5://127.0.0.1:1055`) showed a yellow bar across the top: «You are using an unsupported command-line flag: --host-resolver-rules=…». 5dive did not add that flag; Playwright adds it to every socks5 proxy handed to its `proxy` option. The bar also took height out of every screenshot an agent saw.

- **A proxy with no login is now a plain `--proxy-server` setting**, in the served browser and in a cold run, as input mode already did. The page still leaves from the proxy's IP: Chrome's own socks5 looks the name up at the proxy.
- **A proxy with a login is unchanged** and still goes through Playwright, which answers its password prompt.
- A browser already open keeps its old launch until it restarts (`5dive browser serve <site> --stop`, then open it again).

### Fixed — in input mode, a page is read only once it has loaded, so Amazon's error page is no longer returned as a good read (DIVE-7572), 1.66.4

On exact-swallow (report 617, 1.66.3), the Amazon product read came back as a success with the title `amazon.co.jp/dp/B00D81RNDK`. That is the address Chrome shows while a page is still loading; the screenshot showed Amazon's error page with the tab still spinning. The title was read at a fixed 2.5 s, so the stop for Amazon's error page never saw it.

- **A typed address now waits for the page's own title** (at least 2.5 s, at most 20 s), then for the page to be quiet. Then the error-page and security-check titles are matched. This covers `shot`/`snapshot` with an address, a `goto` step in `act`, and the login check.
- **A page that never loads is no longer a success.** The read stops with "did not finish loading" (exit 76), keeps the screenshot, and marks it `loaded: false`. In `act`, the plan stops at that `goto`. The login check says "not checked" instead of guessing from the address.
- **Not measured here:** the IP the input-mode Chrome goes out on (still open from DIVE-7528), and why the first try said the browser was in use even with `--wait`.

### Fixed — when Amazon refuses a read, the stop says so and no longer sends a person to a handoff (DIVE-7528), 1.66.3

After 1.66.2, the Amazon read on exact-swallow (report 617) still got Amazon's error page (「ご迷惑をおかけしています！」), now in input mode too. The stop called it a security check and told the agent to hand the window to a person, but the page has nothing on it to clear.

- **An adapter can now name its site's error page** (`probe.refused_when_title_matches`). That page stops the read like a challenge (exit 75), and the message says the site refused this read, with no handoff advice. `status` says REFUSED and leaves the login stamp alone. amazon.co.jp names its error page this way and keeps the real checks (Robot Check and the rest) as challenges.
- **Not fixed: Amazon still refuses this browser.** Measured from two Hetzner hosts on 2026-11-02: plain curl read the product and search pages 8 of 8, while a stock server Chrome got the error page on most second pages, whatever the navigation and with JavaScript off. So Amazon scores the server browser, not only the IP or the automation channel. The box measurements through the owner's relay are on DIVE-7528.

### Fixed — Amazon (amazon.co.jp) reads no longer come back as Amazon's error page, and input mode works behind a proxy with no login (DIVE-7476), 1.66.2

Report 617, exact-swallow: every driven read of a logged-in amazon.co.jp came back as Amazon's error page (「ご迷惑をおかけしています！」), returned like a normal read. The owner's own view of the same session loaded the page.

- **amazon.co.jp is now driven the way a person drives it** (input mode: plain Chrome, the screen, keyboard and mouse), like tiktok.com. Its error page is named as a stop, not returned as the page. In a sign-in group, an Amazon verb switches the group's browser to input mode and the next verb on another site of the group switches it back.
- **A proxy with no username and password no longer blocks input mode.** Plain Chrome now gets it as `--proxy-server`, so the site keeps going out through the seat's proxy. A proxy with a login is still refused, because plain Chrome cannot carry the login.

### Fixed — the box login's browser no longer crashes at start (status 133) when its private launch folder can't be made (DIVE-7432), 1.66.1

Report 604, witty-palm: `browser serve` for the box login failed on every site with `chrome_crashpad_handler: --database is required`, even after `sudo 5dive browser setup`, while a hire on the same box worked.

- **Chrome's crash folder no longer falls back to the home.** Each launch gets its own folder under `/tmp/.5dive-browser-<uid>`. When that can't be made, the launch now gets a fresh private folder under /tmp (or /dev/shm), not `~/.config`. On these boxes, `~/.config/google-chrome` can belong to another seat from the days when every seat shared one config folder.
- **`sudo 5dive browser setup` repairs it.** A `~/.config/google-chrome` that the seat doesn't own is moved aside under a name that says whose it was. It is not handed over, because it may hold the other seat's data. This covers the box login, every hire and the seat being set up.
- **A crash at start now says why.** The error names the crash folder Chrome was given and who owns it, and says whether the private launch folder was claimed and, if not, why.

### Added — a saved card fills a card form by part, on any site (DIVE-7381), 1.66.0

The owner can now save a card in the Vault (`sudo 5dive secret link --save=<name> --card`, 5dive CLI). An act fills it by part, like a login: `"saved":"<name>.number"`, `.exp` (MM/YY), `.cvc` and `.holder` (the name on the card). Each part is typed and never shown, and every output is scrubbed of it, as for a password.

- **A card is not bound to one site.** A login is tied to the site of its first use, so a page cannot talk an agent into typing it elsewhere. A card is for paying at the next sign-up too, so it fills on any site. The guards are the low limit its save page asks for and the pay approval, which still asks the owner at the pay click.
- A login used in the same act is still bound as before.

### Fixed — a phone no longer gets stuck zoomed in after Type on the take-over page (DIVE-7379), 1.65.3

lodar, 10-31, Brave on Android: on the Linode login take-over he tapped Type, and the page zoomed in so far that only a corner of the box's screen showed. He could not zoom back out (a pinch there goes to the box's browser), and the bar was off the screen.

- **The Type field's text is 16px**, the size under which a phone zooms the page in on a focused field.
- **Send, or the keyboard closing, takes the page back to its own scale** if it is zoomed in, then lets the owner pinch-zoom again. Checked in Chrome at phone size: zoomed in 5×, after Send 1×, and a pinch still zooms afterwards; without the fix it stayed at 5×.

### Fixed — `status` no longer says UNKNOWN for a box login whose group's browser is busy with another site, and the overview says the same thing (DIVE-7346), 1.65.2

Report 594: an agent asked `5dive browser status bing.com` and got UNKNOWN, while `5dive browser status` called bing.com "served — ready to use" in the same minute. bing.com shares one browser with discord.gg (its sign-in group), and the owner was using that browser for discord.gg in input mode. The status check sent bing.com's check into that browser, which refused it.

- **`status bing.com` now says what is going on:** not checked now, because the browser it shares is serving discord.gg in input mode, and a status check does not switch it. It names the page verb that does (`5dive browser shot bing.com <url>`). The same holds the other way round, for an input-mode site while the group's browser is the automated one.
- **The overview says the same for that site** instead of "ready to use", so the two answers agree.
- `shot bing.com <url>` switches the browser and returns the screenshot, as the line promises (since 1.64.0: on 1.63 the same shot refuses with this UNKNOWN, which matches the report, so that box runs a plugin older than 1.64.0).

### Fixed — a saved login types on a site in input mode, and a take-over of a signed-in browser stays signed in (DIVE-7314), 1.65.1

chill-gorge, 10-30: setting up the DigitalOcean seller account stopped twice. The agent could not type the owner's saved login, and the owner's take-over link opened on the login page.

- **A saved login now types on a site in input mode** (plain Chrome, driven through the screen). Click the field, then `{"op":"type","saved":"<name>.password"}`, or `paste`. It goes through root once, as on a normal page. The value is never in the output, the command line or the audit log. A seat that may not read the Vault is told so by name.
- **Chrome no longer offers to save a password** in a box browser. The owner's Vault is where logins live, and the offer would have copied one into the Google account signed in there. A paste of a saved value already leaves nothing on the clipboard.
- **A login that lasts only while the browser runs survives the browser's own restarts:** a take-over link's switch to plain Chrome, a switch between modes, and `serve --restart`. Before, Chrome dropped it on the restart, so the owner landed logged out. The automated browser now stores such a login itself just before it hands over, so the next Chrome opens with it. A real stop (Done, the idle stop) still ends it, as closing a browser does.

### Fixed — quicker steps: no 90 s wait on a security check, no 30 s wait on a missed `--wait-for`, a 2 s `--expect`, and a big page no longer takes minutes (DIVE-7303), 1.65.0

lodar, 10-30: can our browser be as quick per step as Claude in Chrome? On the fresh-100 bench our snapshot averaged 12.4 s against a 5.9 s median: the time was in a long tail, and the tail had four causes, each fixed here.

- **A page with 1,000 options no longer holds a snapshot for minutes.** OhioMeansJobs wraps its job list in a `<label>`, so every option took the label's whole text as its name: 1,211 refs made a 66 MB tree.json, and the client that reads the daemon's answer searched that growing answer from its start on every chunk. Measured on the bench rig, that page: 179 s, 153 s, 152 s before; 8.2 s, 4.4 s, 4.0 s after (tree.json 194 KB). An option is named by its own text, a name stops at 200 characters, and `session-daemon call` reads its answer in time linear in its size (also: a character split across two chunks is no longer cut).
- **"Just a moment…" is watched for 20 s, not 90 s** (`FIVEDIVE_BROWSER_INTERSTITIAL_WAIT_MS`). On the bench none of ten checks cleared in 90 s, and those ten waits were a fifth of all snapshot time. One that clears by itself does in 5-15 s.
- **`snapshot --wait-for` gives up after 10 s**, as an act's `wait_for` does (`FIVEDIVE_BROWSER_ACT_STEP_MS`), not 30 s.
- **`act --expect` is re-read for 2 s, not 5** (`FIVEDIVE_BROWSER_EXPECT_WAIT_MS`); 147 of 446 bench acts missed and paid the whole window. A reviewed `run` recipe's verify keeps 5 s. The use-browser skill asks for `--expect` only on the act that does the job, not on every click.
- **The first snapshot of the public profile no longer fails** with `net::ERR_ABORTED` (8 bench jobs opened with that exit 69): a load Chrome dropped because the served browser was still loading the same site is that load. One that never left its page (a download) is still the error.
- **A snapshot says when the page was still loading** at the settle bound ("still loading when read"), instead of waiting for a network that never goes quiet.

Bench, the same fresh 100 (Haiku 5.5, WebJudge), against the 1.58.2 run: **median task 105 s → 78 s, 9.1 → 7.5 s per step**, snapshot mean 12.4 s → 7.2 s, finished 32 → 31 of 100 (inside the 24-42 range). Measured with new sites in the public profile, as 1.58.2 had them. On a seat whose default group holds a Google sign-in, a new site joins that group, and before 1.64.2 every call there started a new Chrome (DIVE-7316, below), which hid this gain on such a seat.

`tests/browser_call_stream_unit.sh` 3/3 (new; the old client fails 2), `tests/browser_act_look_unit.sh` 64/64 (N2/N3 abort, W1/W2 wait-for bound), `tests/browser_interstitial_unit.sh` 16/16, `tests/browser_plugin_unit.sh` 2023/2023 (T23a2 names).
### Fixed — a site that joined the Google group keeps its page between acts (DIVE-7316), 1.64.2

On a seat whose sign-in group holds a Google login, every new site an agent opens joins that group (DIVE-7076). Those sites never kept a browser between calls: each act and snapshot started a new Chrome, about 40% slower per step, and nothing said so.

- **The first act on such a site now keeps a private served browser,** as it already did for a site's own login and for the public profile. The next act carries on where the last one stopped. A second site of the same group uses that same browser, not a new one.
- **A snapshot of a joined site is warm too,** like the public profile's (DIVE-6778).
- **Not for a group this seat offers to the box's other seats** (the box's own logins): only a deliberate `serve` holds that browser. The act now says so instead of returning in silence.

### Fixed — the sign-in link for a site shows that site, not another site of its group (DIVE-7257), 1.64.1

lodar, 10-29: the bing.com link showed the Google Play console. Sites of a sign-in group share one Chrome, and the window was shown with whichever tab was last in front.

- **The site's tab comes to the front** when its viewer link is opened (and when the SSH view of `asks open` is made): a tab already on the site, or a new tab on the site's address when none is. No other tab is moved, navigated or closed. A site with its own profile works as before.
- **That tab is the one agents drive from then on**, so the owner watches the tab the agent's next step acts in (it goes back to the first tab if that one is closed).
- Input mode (plain Chrome, no automation channel) cannot list its tabs, so nothing moves there; it says so.

### Fixed — one window for the box's logins, a seat restarts it itself, upload on a normal page, paste in input mode, a new take-over link (DIVE-7237), 1.64.0

The dropshipping team run on 10-29 (DIVE-6902) needed 6 root steps, all from these.

- **CJ's window no longer blocks Shopify.** A group's logins share one Chrome. While one site held it in input mode, every other site of the group was refused ("served in INPUT mode… cannot run"). Now a page verb re-serves that browser the way its own site needs: Shopify's verbs switch it to the normal browser, CJ's back to input mode. Never while a person is in the window, a handoff is open, or another call holds it; the refusal says which.
- **`status` never moves the window** (a status loop used to bring CJ back in input mode and block the rest). It says the check was not done now and why.
- **A seat restarts the box window itself:** `5dive browser serve <site> --restart`, and its own verbs switch it, through the grant it already has (`_serve-offered`, the mode on stdin; no new sudoers line). A stop stays the owner's and now names `--restart`. Also fixed: the on-demand start leaked its lock into the browser it started, so every later start sat out a 90 s wait.
- **`act` takes an `upload` step** on a normal page: `{"op":"upload","selector":"ref=…","path":"/abs/file"}`. The file is read by the calling seat and sent as bytes (the browser may run as another seat), absolute path, regular file, capped at 16 MB, audited, not recordable. A Meta ad picture no longer needs input mode.
- **Input mode takes a `paste{value|path}` step:** the text goes in through the clipboard and ctrl+v, then the clipboard is emptied. Typed key by key, a code editor rewrote the Shopify pixel code (it closes quotes and commits an autocomplete on "," and "."); a paste goes in as it is.
- **An expired or unused take-over link gets a new one:** `sudo 5dive browser asks open <site>` again revokes the old view and mints a new link under the same Done. Refused only while a person is in the window. `asks` lists the command.

`tests/browser_group_window_unit.sh` 18/18 (control: the pre-fix tree refuses the Shopify verb), `tests/browser_act_upload_unit.sh` 13/13 + live arm on CI, `tests/browser_input_paste_unit.sh` 9/9 (bare Xvfb; live arm L15 in the input harness), `tests/browser_connect_shell_unit.sh` 133/133.

### Fixed — the self-hosted login page types on a phone, and looks like the 5dive.ai one (DIVE-7223), 1.63.3

lodar on a self-hosted box, 10-29: the Keyboard button did nothing, and the page did not look like the 5dive.ai hosted viewer.

- **Same layout as the hosted viewer** (shelld's `viewerPage`): a bar on top with the site, one line of help, **Type** and **Paste**, the box's screen under it. ru when the phone asks for it. The phone fit (DIVE-6646) now sizes the window to the area under the bar.
- **Type opens a visible field in the bar; Send delivers what was typed**, the way the hosted page does it. The old button focused a 1x1 input off the page and forwarded each keystroke: Gboard's word composition came out doubled ("hhehelhellhello"), its Backspace never arrived, and some phones never raised the keyboard for it. Latin-1 text goes by the box clipboard and Ctrl+V, emptied after 2 s; other text as Unicode keys.
- **Paste** sends the phone's clipboard at once, or opens the field when the phone will not share it.
- With the field open, Type hides so Paste still fits a phone-wide bar (the hosted page cuts it off; same fix owed there).
- **An upgraded box serves the new page.** `login-link enable` copied the page once and an upgrade never refreshed it; the owner's tap now brings the copy up to the plugin's and restarts the server if it changed.

`tests/browser_viewer_keyboard_unit.sh` 28/28 (each phone sequence wrong on the old handler, copied verbatim as the control); `tests/browser_login_link_unit.sh` 159/159.

### Fixed — no "Restore pages?" bubble after a served browser restarts (DIVE-7204), 1.63.2

A served Chrome is stopped, never closed (a serve restart, a reboot, a drive-mode switch), so the next start drew Chrome's "Restore pages? Chrome didn't shut down correctly" bubble at the top right. The owner saw it in every viewer link, and in input mode a real-mouse click could land on it.

- Every kept-profile launch passes `--hide-crash-restore-bubble`: the session daemon (both modes), the driver, `serve`'s plain Chrome and `auth` with a display.
- Before each of those launches the profile is marked as cleanly exited (`lib/clean-exit.cjs`), in case a Chrome version drops the switch. Old tabs are not restored; nothing else in the profile changes.

`tests/browser_restore_bubble_unit.sh` 23/23 here (9 red on 1.63.1); its live arms run on CI's Xvfb + Chrome with a kill -9 control.

### Fixed — a box-wide browser change run without sudo just works for an agent that may, or names who can (DIVE-7183), 1.63.1

`adblock on|off`, `login-link enable|disable`, `config drive=` and `setup` stopped with "Run: sudo 5dive browser …". The agent reading it has an owner with no terminal, and a weaker model stopped and asked the owner for root (DIVE-7172, fixed then for voice only).

- **A seat whose sudo allows the exact command gets the result:** asked with `sudo -n -l` (runs nothing, never prompts), then the same arguments re-run through `sudo -n 5dive browser …`, `--json` kept. Root never reaches the question, so it cannot loop. Only the copy the CLI dispatched re-runs, from its top-level shell.
- **A seat without it is told who can:** up to three running admin colleagues, the lead first, with a ready `5dive agent send` line, and never to hand its owner a command.
- The two setup-retry warnings say to run `5dive browser setup` again instead of a `sudo env …` line.

`tests/browser_root_reexec_unit.sh` 16/16.

### Added — an agent signs up with the owner's Google already on the box, and the owner gets one line for each sign-in (DIVE-7168), 1.63.0

Found on the Dropshipping rerun box (10-28, 1.59.0): the owner's Google sign-in sat in the box seat's browser (the Main group `asks open shopify.com` served), Clicker's own Main was empty, so cjdropshipping.com opened in Clicker's public profile and its "Continue with Google" asked for an email. The owner got a one-time link only to tap "Continue as …". lodar: *"from now all browser does any job - human not needed"*.

- **A page verb on a new site joins the box's default group** when the seat's own group has nothing to share (DIVE-7076 is tried first) and the box's group holds a site the box already offers. Root links it into the box seat's store and the box offers it, so the seat acts on it through the broker, in the browser that holds the owner's Google. One line says so. Both the URL form and the named form.
- **No new reach.** The box's group must already hold an offered site, so the seat could already act in that browser; the join adds a name, never a cookie. Only the site named on the command line joins, never one a page links to. `group default --none` or `FIVEDIVE_BROWSER_NO_BOX_JOIN=1` turns it off; an own profile of the site, an IP host and a labelled account keep today's answer.
- **The root hop is `_join-offered`**, one site on stdin, granted by `setup` beside `_serve-offered` to the same group. It re-derives the caller, refuses the box seat, a seat with no store, a seat with its own profile of the site and a site the box already offers, then drops to the box seat (`_join-box`), which re-checks its own group. The box's audit row names the seat that asked.
- **It is no login of its own until a person signs in to it**, as with DIVE-7076: the offer carries `joined=page`, so a brokered seat does not probe it or call it logged out.
- **The owner's record.** Both step loops print the Google page a click or key was allowed on (the chooser, "Continue as …", a basic consent) and the account it used (lib/google-signin.cjs `stepGrant`). The act sends the owner one line, "clicker signed in to cjdropshipping.com with your Google account user@example.com (name and email only)", through `agent send owner` (5dive CLI with DIVE-7164), once per site and account in 15 minutes, and keeps it in the seat's `signins.jsonl`. With no route to the owner the agent is told to put the line in its report. A password, a code, a robot check or a wider grant still stops or asks, as before.
- The use-browser and connect-site skills say: make the account yourself, ask only at those stops, and only for a site the task names.

`tests/browser_box_join_unit.sh` 39/39; its N1 arm runs origin/main's `bin/browser` and B1 renders in the public profile with nothing joined (negative control).

### Fixed — going to the pay page is not paying, and one owner yes is enough (DIVE-7164), 1.62.0

Found on the Dropshipping Team trial's clean rerun (DIVE-6902). The owner said yes to "fill the order to the pay button", and the browser stopped anyway on Shopify's "Secure Checkout" link, as a payment, with $2.99 off the cart as its amount. The second yes took a shell.

- **Checkout is not pay.** Checkout, Check out, Proceed to checkout and Proceed to payment left the pay words. The page they open shows the total and takes nothing; the button that charges (Pay, Place order, Complete purchase, Buy, Subscribe, and Complete/Confirm/Finish/Submit checkout or order) still stops.
- **The amount is the Total.** The owner's ask read the first line with "total" in it, which on a checkout is the Subtotal. It now reads a line with the word Total.
- **One yes.** A stop that reached no chat now names the one gate whose yes is the approval: `5dive task need <row> --type=approval --browser-ask=<id>` (5dive CLI with DIVE-7164). The use-browser skill says so.

`tests/browser_pay_checkout_unit.sh`, 9 arms; P5 runs the 1.59.0 table (a64e495) and it stops "Secure Checkout".

### Added — a seat connects CJdropshipping with no root: the site drives in input mode by itself, and a key it only lets you copy goes straight into the secret store (DIVE-7171), 1.61.0

Found on the Dropshipping Team's live CJ run (DIVE-7163): CJ's API page never took a click in the automated browser, and the new key, shown masked with only a Copy button, could only be moved into the secret store from root.

- **`cjdropshipping.com` ships an adapter with `"drive": "input"`.** With input mode on, the agent made the API app and the key in under 5 minutes; before, switching took `sudo 5dive browser config drive=input` and a serve restart, which a standard seat can do neither of. Pay in this mode stops only a step the agent marks `"kind":"pay"` (the adapter says so).
- **`5dive browser clipboard <site> --to-secret=<NAME> [--connector=tools]`.** The daemon reads the window's clipboard and clears it; the text is piped into `5dive secret write <NAME> --connector=tools` and never printed, written to a file or put in argv. Input mode only; refused while the owner has the window or a person is in the viewer, since the clipboard may then hold what they copied. A standard seat saves its own `tools` key through the seat-secret grant (5dive CLI with DIVE-7168); on an older CLI the store's refusal is passed on and nothing is saved.
- The use-browser skill's input-mode file says how: click Copy, then `clipboard … --to-secret=`.

`tests/browser_input_drive_unit.sh` RC1-RC7 (the verb against the fake daemon and a fake CLI: value on stdin byte for byte and never in the output, lease held, empty clipboard, no `--to-secret`, an automated-browser site, a bad name, a refusing store), K7 (`lib/x11.cjs` reads a clipboard another X client holds on a bare Xvfb, UTF-8 whole, and nobody owns it after), L15 (live Chrome: Ctrl+C in a textarea comes back whole, a second read finds nothing, refused during a handoff). On 1.59.1 the RC arms are red: `unknown: 5dive browser clipboard`.

### Fixed — on a self-hosted box the owner can open an agent's login ask with no hand step, and a failed open leaves the ask waiting (DIVE-7156), 1.59.1

Found on the Dropshipping Team rerun (DIVE-6902): an agent asked the owner to log in to shopify.com, and `sudo 5dive browser asks open shopify.com` failed with "no profile directory for seat 'claude'", then closed the ask without telling the agent. The setup the message named could not fix it.

- **Every setup makes the owner's store.** A login link redeems as the box seat (`claude`), which holds the owner's logins, and no setup made its store: a person's setup made the registry seats' and their own, a hire its own. Now a person's setup and every hire (agent create's setup, the one a self-hosted box always runs) also make `claude`'s store when the account exists and the store does not.
- **`asks open` makes it too** if it is somehow missing, before it serves the site.
- **A failed open leaves the ask waiting.** Opening spends the request code before the browser starts; the code is now held aside and put back on a failure while the ask is in date, and the owner is told to run the same `asks open` again. An ask past its time still closes.

`tests/browser_setup_backfill_unit.sh` B6/B7 (root, a person and a hire each make `claude`'s store; 1.59.0 does not); `tests/browser_connect_shell_unit.sh` F (links on and off: a failed open keeps the same code, the next open works; an expired ask still closes), S (a missing store is made before the serve), M (1.59.0 closes the ask on the same failure).

### Added — on a self-hosted box linked to the 5dive app, a login or check ask arrives in the agent's app chat as one Connect link (DIVE-7133), 1.59.0

Found by main's easy-login count (DIVE-6822): on a fresh self-hosted box linked chat-only to the app, `connect-request` sent the ask to the box's login shell, and signing a site in took SSH. The owner already reads each agent's chat in the app.

- **The app chat comes first** (then Telegram, then the login shell). Root mints the ask and taps it at once (the app cannot call the box back), and posts ONE agent message to the box's API with the box token: the text says what is asked, and the one-time link (the box's own viewer, 30 minutes) rides only in the message's metadata, so a phone push never carries it. **Done** and **Not now** come back to the agent as a chat message; `5dive browser connect-done <site>` closes the view and prints the verdict, as a Telegram Done does.
- **The link is on the box's own https.** `login-link enable --via=box --host=<name>` puts the login-link server behind the front `5dive secret https` makes (5dive CLI with DIVE-7133, which forwards `/browser/viewer/` to it), so the two no longer fight over ports 80 and 443. With no front yet, the first ask runs `5dive secret https enable --via=auto` (an IP certificate, then sslip.io) in the background, about 2 minutes, then posts.
- **No https possible** (behind a home router): the chat says so in one line and gives `sudo 5dive browser asks`; the ask waits in the login shell and the agent is told.
- A box not linked, or a hosted box, keeps today's path.

`tests/browser_connect_app_unit.sh`, 75 arms with a fake API on loopback (F3: the background set-up survives the hangup when the call returns, under a pty); O6 runs the same fixture through 1.58.7 and nothing reaches the app. `browser_connect_shell_unit` 84/84, `browser_connect_request_unit` 284/284, `browser_login_link_unit` 148/148.

### Fixed — a signed-in Shopify admin reads signed in, and two sites of one sign-in group are not probed at once (DIVE-7079), 1.58.7

Two gaps from the Dropshipping Team trial (DIVE-6902). Both made `status` say a working login was gone, so the team stopped and waited for a person.

- **`shopify.com` has an adapter.** With none, the generic check read the "Log in" link in shopify.com's public header and said "session expired" while admin.shopify.com was signed in. The adapter probes the admin. Measured on the trial box: two throwaway profiles land on accounts.shopify.com's login (behind a Cloudflare check from a server), which the logged-out marker matches; the signed-in store matches the signed-in marker, and `status` read `authenticated` where 1.58.2 read `session expired`.
- **One profile directory, one probe at a time.** Sites in a group are links to one Chrome profile (DIVE-6013), and `status` ran up to three probes side by side (DIVE-6582), so google.com and shopify.com in the group Main opened that profile twice and the second died on Chrome's SingletonLock ("File exists"). `status` now runs the sites of one directory one after another, and different directories still side by side. Each site keeps its own line.

`tests/browser_status_group_serial_unit.sh`, 12 arms, with a fake Chrome that holds `SingletonLock` as Chrome does; S4 runs the same layout through 1.58.2 (`STATUS_BASELINE_BIN=`) and it clashes.

### Fixed — a new site uses the Google sign-in already in the default group, not the signed-out public profile (DIVE-7076), 1.58.6

On the Dropshipping trial box the seat's Main held a live Google sign-in, Clicker opened shopify.com's sign-up with a page verb, and it ran in the public profile, so "Continue with Google" asked for an email. Joining a group happened only in `auth` and `serve`, the person's verbs, and `group move` refused a site with no profile.

- **A page verb on a new site joins the default group** when that group already holds a site (a sign-in to share), and says so in one line: `shopify.com joined Main, so it opens in Main's browser and the sign-ins there (google.com) count here. To keep it apart: 5dive browser group move shopify.com --own`. Both the URL form and the named form (`shot shopify.com <url>`). An empty Main, `group default --none`, a labelled account, a group that already holds another account of the site, an existing per-site profile, and an IP or localhost host all keep today's answer.
- **It is no login of its own until a person signs in to it:** not probed before a render, not in `status`, `probe-all` or the drift check, so it is never reported "logged out". `auth <site>` clears that.
- **`group move <site> <group>` links a site that has no profile yet**, a seat-runnable join with no person step; `--own` on such a site says it has none.

`tests/browser_page_join_unit.sh` 30/30; on origin/main's `bin/browser` its J1 arms go red (negative control). `tests/browser_groups_unit.sh` 55/55, `tests/browser_google_signin_unit.sh` 65/65, `tests/browser_page_check_unit.sh` 39/39.

### Fixed — a login or check request on a self-hosted box with no Telegram reaches the owner, never "use the dashboard" (DIVE-7078), 1.58.5

In the Dropshipping trial the Clicker, on a self-hosted box with nobody paired on Telegram, asked for an X login and got "Ask the owner to use Connected sites in the 5dive dashboard", a page that box does not have. The owner seat had to mint the viewer link by hand.

- **The ask waits in the owner's login shell.** With no front and nobody who can tap a button, `connect-request <site>` and `connect-request <site> --challenge --url=<page>` exit 0. Root keeps the request code; a summary with no secret in it goes to `/var/lib/5dive-browser-asks` (0755, since `/var/lib/5dive` is 2750), and `/etc/profile.d/5dive-browser-asks.sh` prints it at the owner's next interactive login. The hook is plain sh with no 5dive command in it, and is quiet for agent seats.
- **`sudo 5dive browser asks`** lists what waits. `asks open <site>` is the tap: a one-time link on the box's login-link host when login links are on, else the SSH steps to the same window. `asks done <site>` is the Done tap: the same revoke, stop and probe (or, for a check, the hand-back and look), then the agent is told with `5dive agent send`. The agent never sees the link or the code; a code minted for the shell cannot be claimed by a button or by the agent's own `_connect`, and a button's cannot be claimed by `asks`.
- **An SSH handoff with nobody to message** also lands its steps there, with a Done.
- **No message on these paths names a dashboard**, and the connect-site skill and AGENTS.md say what to do on such a box. A hosted box, and a box whose owner taps on Telegram, are unchanged.

`tests/browser_connect_shell_unit.sh` 84/84; on the pre-fix tree its N arms see today's die (exit 69, the dashboard words). `tests/browser_connect_request_unit.sh` 284/284 and `tests/browser_login_link_unit.sh` 148/148.

### Fixed — `sudo 5dive browser setup` gives a browser to the seats hired before it (DIVE-7075), 1.58.3

A self-hoster who imported a team first and added the browser after got "browser ready: agents you hire get a browser" while none of the twelve seats already hired could open a page. A store was made only at `agent create`, with the plugin already on, and the fix was `sudo env FIVEDIVE_BROWSER_SEAT=agent-<name> 5dive browser setup`, a line no owner would guess.

- **Setup back-fills.** Run by a person (root, or the same line from a sudo user), setup now makes a store for every registry seat that has a unix account and no store, by running itself as that seat's hire: the same store, probe timer and rendezvous `agent create` makes. It prints `browser store made for N seat(s) hired before the browser: …`.
- **The serve grant stays on the box seat's group**, as `agent create` pins it (DIVE-5478), so a back-fill never re-points it at a seat's private group (DIVE-5740).
- **A sandboxed seat is skipped and named** with the command that makes its store, as at create. A seat that has a store, and a registry row with no unix account, are left alone. A hire (`FIVEDIVE_BROWSER_SEAT` set) never back-fills.

`tests/browser_setup_backfill_unit.sh` 29/29; on origin/main's `bin/browser` its B1 arms go red (negative control). `tests/browser_setup_stack_unit.sh` 128/128.

### Fixed — Shopify admin's product form is listed whole: the Description editor and the Status options get refs (DIVE-7007), 1.58.2

On a Shopify trial store the Dropshipping Team's Clicker could not list a product: it called Title, Description and Status "fields the browser tool cannot reach" and saved nothing. Measured on the trial box's new-product page (`lib/aria.cjs`):

- **A rich-text editor is a text field.** The Description is TinyMCE, an iframe whose `<body contenteditable>` has no role, so the map listed its toolbar and not the field. An element that starts an editable region and names no role is now a `textbox`: `ref=frame:Rich Text Area >> textbox/Rich Text Area. Press ALT-0 for help.`
- **A web component is named by what it draws.** Each Status option draws its label and its small print through two `<slot>`s; `textContent` reads only the light DOM, so the map offered `clickable/Not visible on selected sales channels or markets` and never said "Draft". When an element's text crosses a shadow root or a filled slot it is now read in drawn order: `clickable/Draft Not visible on selected sales channels or markets`. Elements without either keep their old names, so no other ref changes.
- **Slotted small print is not a second clickable.** The cursor test now asks the parent the element is drawn in (its slot, or a shadow root's host), not `parentElement`.
- **`--wait-for=<css>` looks into open shadow roots**, as a step's selector already did: `--wait-for=input[name=title]` waited 30 s for a field `fill` could reach.

Title, Price, Status, Save and Discard already had refs once the form had drawn. Live with this walk on the trial store, refs only: fill Title, Description and Price, click `button/Status`, then the Draft option, then `button/Save`. The product saved as Draft with all four values, read back after a reload, then deleted. `tests/browser_page_map_unit.sh` 48/48, four new mutants each red.

### Fixed — login links turn on for a self-hosted box: the HTTPS front can read its own config (DIVE-6980), 1.58.1

`sudo 5dive browser login-link enable --via=ip` (and `--via=sslip`, `--via=domain`) ended in "no valid certificate ... after 2 minutes" on every fresh self-hosted box. The certificate was never the cause: the HTTPS unit runs Caddy as user `caddy` with `--config /var/lib/5dive/browser-link/Caddyfile`, and `/var/lib/5dive` is `root:<seat> 2750`, so Caddy could not reach its config and restarted every 5 s. The unit now hands the Caddyfile in with `LoadCredential=` and runs `--config %d/Caddyfile`: systemd reads it as root and gives Caddy its own read-only copy. `/var/lib/5dive` keeps its permissions, since it holds the box's secrets. Re-run `login-link enable` to rewrite the unit; a box that worked around it with `setfacl -m u:caddy:x /var/lib/5dive` can drop that ACL. `tests/browser_login_link_unit.sh` E13 checks the unit's user can read the config it names, with the old in-place path as the negative control.

### Changed — the page map reaches inside frames, and a step follows a ref into one (DIVE-6966), 1.58.0

The third gap from DIVE-6965's cause table. Chase's IRA calculator sits in a cross-origin iframe: `snapshot` listed none of its controls, and OpenClaw passed by snapshotting the frame and pressing ArrowUp on each slider. Now (`lib/aria.cjs`):

- **Every drawn child frame is walked**, cross-origin too, with the same walk through Playwright's handle on it (nested up to 3 deep, the first 20 frames, 3 s each). Hidden frames and 1x1 tracking pixels are skipped.
- **A frame's refs name the frame**: `ref=frame:<title, aria-label, name, id or host> >> slider/Annual contribution`. Two sibling frames with one name take `#n`. Each frame counts its own `#n`, so no ref outside a frame changes.
- **Every step op follows it.** The ref resolves to one selector that enters the frame (Playwright's `internal:control=enter-frame`, what `frameLocator` builds), so `fill`, `type`, `click`, `press`, `select`, `upload`, `wait_for` and the re-find need no frame code. The owner's check (pay, publish, send, delete) reads the control in its frame.
- **`--expect` reads frame text** and field values, so a result shown inside the calculator verifies.
- A step on the page's own control does not visit frames, so it costs what it did.

Live on the rig's Chrome, Chase's traditional IRA calculator: 80 → 88 refs, sliders 0 → 7, all as `frame:traditional-ira-calculator >> slider/…`; `press ArrowUp` on the first moved it 25 → 26, the owner's check read it in its frame, and `snapshot` listed exactly what the walk did. The walk took 89 → 174 ms. Unit file: `browser_frames_unit.sh` 38/38, four mutants each red.
### Added — a saved login is a pair with an optional 2FA code, and an agent at a sign-in page asks to sign in once or save it (DIVE-6973), 1.57.0

- **Fill by field.** A Vault item holds a login, a password and an optional 2FA key. An `act` step names one: `"saved":"github.login"`, `"github.password"`, or `"github.2fa"`, which types the current 6-digit code. A bare `"saved":"<name>"` is still a one-value item, so DIVE-6844's items keep working.
- **One root hop, now through the CLI.** Root asks `5dive secret _reveal --agent=<seat> --host=<site> <refs>`, which opens the encrypted Vault and writes down who used which item where. A box whose CLI has no such verb is read directly, as before. The 2FA key never leaves root: root turns it into the current code (lib/totp.cjs, the key on stdin) and hands over only the code, which every output is scrubbed of like the other values. The binding to one site is by item, so a pair's login and password go together.
- **`5dive browser login-ask <site> [--url=<sign-in page>]`.** At a sign-in form with nothing saved, the agent never asks for a password in chat. This sends the owner one message in their language, with the tip to use a separate account for agents, and two buttons: "Sign in once" (recommended; the Connect flow) and "Save in Vault" (the box's one-time page for login, password and 2FA key, minted by root as `secret link --save=<name> --pair`, or a one-field page on an older CLI). The save link rides only a URL button, so Telegram's preview bot cannot spend it. A second ask for the same site within 7 days puts the Vault first and marks it recommended, because a sign-in that keeps dropping is what the Vault fixes. It uses the `_connect` grant every seat already has: no new sudo grant.

### Changed — the page map lists what a person can click: shadow roots and role-less clickables (DIVE-6965), 1.56.0

On bench v3 OpenClaw passed 14 tasks that 5dive failed. On 4 of them the control was on the page and `snapshot --interactive` did not list it, so the agent guessed selectors until it gave up. OpenClaw's snapshot listed them. The walk now does too (`lib/aria.cjs`, still one walk for `tree`, `snapshot` and a step's `ref=`):

- **A shadow root is walked where its host stands.** FedEx's cookie banner (Usercentrics) keeps its buttons in one; the agent could not dismiss it and every later click hit the banner. A label or id inside a shadow root names its field from that root. The step finds the marker because Playwright's CSS pierces open shadow roots. A closed root stays shut.
- **A role-less element a person would click is offered as `ref=clickable/<text>`**: drawn with a pointer cursor its parent does not have, or carrying an onclick, and neither inside a link or button nor holding one. WebMD's calendar arrow and day cells were divs like this: `ref=clickable/<` now moves the month.
- **Not yet: iframes.** An embedded calculator (Chase's IRA tool) is still out of the map; a frame needs refs that every step op can follow into it, which is its own change.

Live, old walk vs new on the rig's Chrome: FedEx's rate page 40 → 48 refs, with REJECT OPTIONAL COOKIES and ACCEPT ALL COOKIES now among them; WebMD's ovulation calculator 83 → 123 (the 40 calendar cells and arrows); Coursera's home page 189 → 189 (no noise). Unit file: `browser_page_map_unit.sh` 29/29, three mutants each red.

### Added — an agent types a login the owner saved, and never sees it (DIVE-6844), 1.55.0

The owner saves a login or a detail once, through the box's one-time link (`5dive secret link --save=<name>`, from the app). It goes from the phone to the box only, into a root-only store no agent can read. An `act` step names it instead of carrying it: `{"op":"fill","selector":"ref=textbox/Password","saved":"linkedin-password"}`. Names: `sudo 5dive secret saved ls`.

- **The act goes once through root.** The seat cannot read the store, so `act` re-runs itself through sudo (the `totp import` rail). Root reads only the names asked for, drops back to the agent, and hands the values over on a private pipe, never on a command line or in the environment. The executor gets them from a 0600 file in the agent's own stage, and the plan is now built from that file for every act, never from a `jq` argument.
- **Nothing the act leaves carries the value.** page.html, the page's text, tree.json, the executor's messages and the payloads an owner's approval shows are scrubbed (raw, JSON- and HTML-escaped), and no picture is kept for that act: a login in a plain field would be in it.
- **A saved login is for one site.** The first act that types it binds it to the site it starts on (`saved.hosts`, root-only); a later act that starts anywhere else is refused, and both executors check the page they are on before each fill, so a redirect or a click away cannot carry it to another site. A page cannot talk an agent into typing the owner's password into a form of its own. The owner's rewrite or remove clears the binding.
- **Refused, before anything is typed:** a saved name on a step that is not fill or type, a saved step that also has a value, a bad name, `--record`, a name nothing is saved under (it says where the owner saves one), and a seat with no sudo for it.
- **Not a wall against the agent itself.** The browser that types it runs as the agent, so an agent set on reading it back out of the page can. It keeps the value out of the chat, the transcript, every command line and every log, and no verb prints it.

Unit files: `browser_saved_fill_unit.sh` 30/30 (the live sign-in arm runs where Chrome is), `browser_act_look_unit.sh` 56/56, `browser_act_download_unit.sh` 25/25, `browser_totp_unit.sh` 40/40.

### Changed — an act answers with what it changed, not the whole page, and a step stops sending the model to the picture (DIVE-6795), 1.54.0

After 1.53.0 a bench step still cost 7.7-8.9 s against about 4 s for agent-browser and playwright-mcp. About half was the act itself, half the model's own time between calls, which grows with what each call hands it (17 KB a call against about 2 KB). What changed:

- **An act on a served browser prints what the steps changed** since the agent last saw the tab (a snapshot or an act): the interactive refs that appeared (`+ ref=…`) and went, and the new lines of text, capped at 60 refs and 1.5 KB. The served browser remembers each tab (`lib/look.cjs`). `page.md` is no longer extracted after every act (Defuddle cost each act 0.9-4 s): it is the page's plain text, the text `--expect` reads. `act --full` extracts and prints it as before, and a cold run still does. `after.json` carries the change as `look`, `--json` as `changed`.
- **The act report arrives split**: the document, the picture and the refs on lines of their own, so `bin/browser` stops parsing megabytes of HTML as JSON six times over (1.6 s on a long article).
- **An `--expect` that only a form field matches says so.** A typed ZIP code is on screen, but a page's text never carries an input's value, so `fill 75201 --expect=75201` printed NOT VERIFIED and the model opened the picture to find out why. Field values are now read and reported, and that miss says the words are only what was typed. They are never graded: a save that failed still shows the title that was typed, and counting it would read `verified`.
- **A failed or unverified step says to check what changed, above**, not "look at page.png before retrying": the model did, after most failures, and an image costs every later call.
- **A failed step's error drops Playwright's 30-line call log** and keeps its first line and the one reason worth reading (what covers the element, not visible, not enabled).
- **`snapshot --interactive` prints up to 300 refs** (was 60). Past 60 the model read `tree.json` instead, 20-42 KB of JSON a page.
- **A list of options shows its first 8** in what an act changed: a country list's 230 options pushed every other new ref out.
- **`snapshot _public` with no URL reads the page the browser is on**, as `act` already did. It was a usage error, then a second call.
- **A first snapshot no longer dies on the site's own redirect.** The served browser starts on the first URL; when the site redirected it (`/` to `/home`) during the snapshot's load, the load threw "interrupted by another navigation" and the call exited 69 (2 of 5 jobs). The load that won is waited for.

Measured on the same six jobs and rig as 1.53.0 (Haiku 5.5, one run each): all six finish on every build. The six jobs took 709 s and 999 s in all on two runs of this build (one job took a 436 s detour through an archive page the other run never opened), against 1169 s on 1.53.0 and 792 s for agent-browser; the median job 113 s and 144 s, against 187 s and 103 s. Per call it is 7.3-7.4 s, against 8.9 s: a call now does more, and the cheap ones are gone (reading `tree.json`, a usage error, a missing `page.md`), so the per-call figure stopped tracking how long a job takes. The 5 s per call the row asked for is not met. Both runs graded `--expect` on field values too; that was taken back before release (above), which only changes what an act on a typed value prints. Unit files: `browser_act_look_unit.sh` 56/56, `browser_plugin_unit.sh` 2017/0. The 12-task set is owed on this build (the rig's plan is out until 27 October).

### Changed — each browser step costs less: no reload, no fixed waits, a warm extractor, a quick fail (DIVE-6778), 1.53.0

On the Online-Mind2Web matrix (cic-arm-b, Haiku 5.5 on every arm) a 5dive step took 13.3 s, against 4.6 s for agent-browser and 4.3 s for playwright-mcp. The step counts were close. Six of those jobs (four that timed out at 10 minutes, two that passed) were timed call by call, then phase by phase inside the session (a timing build of the served browser, not shipped).

What a step paid, and what it pays now:

- **`snapshot <url>` reloaded the page it was already on**, after every act: a full load plus the settle (8.8 s median), and it threw away what the act had done. The page the browser is on is now read as it is (`tree` and `links` too). `snapshot https://www.amtrak.com/` that lands on `/home` counts as on that page, so the next `links` does not load the site again.
- **`read` and `links` on a served profile stopped the browser and read cold.** They read in a tab of the served browser now, and the page text is extracted there, warm, by the same pinned extractor (`lib/extract.bundle.cjs` keeps its CLI).
- **A fixed 1.2 s settle after every act, act goto, snapshot load and read tab.** It now ends once no document, XHR or fetch request is in flight and the DOM has been still for 0.25 s, which is how playwright-mcp waits for an action. A page that polls or animates waits the old 1.2 s, never more.
- **A 1 s wait for a popup after every click or key press**, then the settle on top. The popup wait now ends when the page is quiet (a window a click opens arrives in its handler; one that waits on a request keeps that request in flight), and the re-read does not settle again.
- **A click under a cookie banner waited 5 s, then failed.** When something else sits on the element's centre, the click gets 1.5 s and the step says what covers it. A ref whose element is not rendered at all (a closed menu's link) is not offered, and a styled checkbox's hidden input is clicked through its label.
- **An agent's step waited 30 s** (a `wait_for`, or a click on something that never becomes clickable). `act` steps get 10 s (`FIVEDIVE_BROWSER_ACT_STEP_MS`); a recipe keeps 30 s. After a failed step nothing is waited for, and the re-read settles 0.3 s.
- **`5dive reflex status` was asked on every act** (0.5 s). The answer is kept for a minute for the step loop only; `propose` still asks every time, so turning reflex off is never missed.
- **One `read` of a page whose script never yields held the session for over seven minutes**, and every call behind it was refused as busy. Each page of a `read` gets 40 s (`FIVEDIVE_BROWSER_READ_PAGE_MS`), a loading screen 20 s.
- **`--expect='(?i)store'` never matched.** A leading `(?i)` is how a model writes "any case"; `grep -E` and the JS poll read it as a broken group, so an act on a page that matched waited out `--expect-wait` and then read NOT VERIFIED (four Best Buy acts in one job). The match is case-blind already, so the flag is dropped.
- **`act` told the model to open `page.png`** when nothing re-graded it, and it did after 12 of 34 acts (5.6 s each, and an image in every later call). It now points at the `page.md` it has just printed.

Bench adapter: it rendered the `read`/`links` pictures with a second Chrome beside the agent's, on 2 cores. That half was the adapter's, and it is fixed in the bench, not here.

Measured on the six jobs (per-call wall, median over jobs): 1.51.0 14.5 s with four of six timed out; over the last three builds 7.7, 8.2 and 8.9 s with six of six finished on the last, against agent-browser 3.8 s and playwright-mcp 3.9 s. That is not yet the 5 s the row asked for. What is left is about half the model's own time between calls (2-4 s against their 1.8 s) and half the act itself (6.9-8.3 s median, against about 2 s for a whole agent-browser call), which still extracts `page.md` in a fresh process after every act. Our 12-task set was 12/12 on the build before the settle and popup changes; the re-run on this one is owed (the rig's plan is out until 27 October).

Arms: `tests/browser_settle_unit.sh` S1-S21 (the quiet settle, the request watch, the covered click, the popup wait), T23a/T23h, T34i, T40g/T40h in `tests/browser_plugin_unit.sh`, V7 in `tests/browser_act_expect_visible_unit.sh`.

### Fixed — several pages in one `read` really load at the same time when the browser is served (DIVE-6771), 1.52.1

On the bench rig, R1's `read <PostgreSQL> <MySQL> <SQLite>` took 35-40 s in 1.51.0, slower than three separate reads (about 9 s each). The rig's profile was served (a warm session up), and on that path `read` sent the session one `render` per page. The session takes one request at a time, and each render waited `--wait`'s 8 s for real (to `--dump-dom` it is a virtual time budget), then took a screenshot a read never uses.

- **One `read` request to the session, every page in its own tab, all loading at once** (new session op `read`). Each page waits the short settle the cold executor's `read` waits (1.2 s); an explicit `--wait=` still wins. No screenshot.
- **A session started by an older release, or an input-mode site, falls back** to one render per page, with the settle instead of 8 s. The old session's refusal of the new op is not shown.
- Measured on the bench rig (2 cores, another bench running): the three pages in one call took 20.2, 13.2 and 11.8 s, against the slowest single read of 18.9, 14.8 and 11.8 s back to back. On 1.51.0 the same three took 39.4, 41.1 and 39.4 s.

Arms D1-D11 in `tests/browser_read_many_unit.sh` (a fake served session): one `read` request carrying all three urls and the settle, three 2 s pages in under 5 s, a failed page named while the others land, and the fallback for an old session. 7 are red on 1.52.0.

### Fixed — `upload` closes a file chooser that ignores its keys, so the drop fallback runs (DIVE-6775), 1.52.0

On chill-gorge, `upload{x,y,path}` still failed every time after 1.49.0: "the file chooser did not take … (still open after Open), and it would not close on Escape; nothing was attached". The chooser stayed open over the page. It took neither alt+o nor Escape, but a mouse click on its Cancel closed it, and a `drop` then attached the file.

- **A chooser that will not close on Escape is closed with no key**: the step sends it WM_DELETE_WINDOW (`lib/x11.cjs` `closeWindow`), which is what a window manager's close button sends, and GTK treats it as Cancel. Then the same file is dropped on the same point, as before.
- **The step says which way the file went**: "so it was closed (Escape) and the file was dropped…" or "(a window close)".
- **A chooser nothing closes names the way out**: "Click its Cancel at about x,y with a click step, then drop the file instead". The point is worked out from the chooser's size (bottom right, left of Open).
- `FIVEDIVE_BROWSER_CHOOSER_CLOSE_KEY` sets the close key (default `Escape`), and `FIVEDIVE_BROWSER_CHOOSER_WINDOW_CLOSE=0` skips the window close. Both are for the harness, the same as the Open key.

Arms in `tests/browser_input_drive_unit.sh`: K6 (bare Xvfb: the close message reaches the dialog and it is gone once it answers), L14d (live Chrome, Open and Escape both dead: the window close shuts the chooser and the drop attaches the file), and L14e (the window close skipped too, which is 1.51.0's path with a dead Escape: the step fails with "nothing was attached" and names Cancel's point). K6 is red on 1.51.0 (`closeWindow is not a function`). L14b now also checks it says "(Escape)".

### Changed — cheaper and faster per browser job: a small skill, several pages in one `read`, a `read` that prints the page's head (DIVE-6732), 1.51.0

The public bench prints cost per job, and Hermes beat us 2.5x on it ($0.0023 against $0.0057, Haiku 5.5). main's breakdown of the 1.48.0 runs: steps are not the gap (5D makes 4-7 model calls, Hermes 6). The gap is what every call re-reads. The use-browser skill was 23.7 KB (~5.6k tokens), loaded on every job and re-read by every later call. `read` printed whole articles (40.5 KB plus 12.9 KB in R1-r2). And wasted steps: two runs ran `5dive browser --help` (6.8 KB), one sent `act --steps='[]'`. DIVE-6731 also found R1 at ~37 s against OpenClaw's 22.4 s: three ~9 s Wikipedia reads queued on one profile's lease.

- **`use-browser` is a 5.2 KB core**: snapshot, act by ref, verify; the exact shape of every `act` step with one example; "never run `--help`, `status` or setup first"; read several pages in one call; the pay rule; the hard stops. The rest moved, unchanged, into `skills/use-browser/references/` (`lessons.md`, `logins.md`, `input-mode.md`, `paying.md`, `repeat.md`), which the core names with when to read each.
- **`read <url> <url>…`** (up to 5): one lease, one executor call (new driver mode `read`) with every page in its own tab loading at once, and the pages derived side by side. Every url must open in the first one's profile.
- **`read` prints the page's head**: front matter and facts whole, then the text up to 6000 characters (shared across the pages of one call), cut at a line, with one line naming the complete `page.md`. `--full` prints everything. `page.md` and `--json` are unchanged.
- Measured on this box: the pinned extractor alone takes 3.3 s (SQLite) and 6.0 s (PostgreSQL) of a Wikipedia read.

Arms: `tests/browser_read_many_unit.sh`, 28 arms; 16 of them fail on 1.49.0. The skill-text pins in `browser_plugin_unit.sh` (T33m, T46e), `browser_routine_delta_unit.sh` (R6) and `browser_claude_in_chrome_unit.sh` (C6) now read the reference file the text moved to, and the core is checked for pointing at it.

### Fixed — the captcha button loads the page first, says "captcha" only when there is one, and a late tap gets a fresh button (DIVE-6725), 1.50.0

On exact-swallow, an agent sent its owner three "clear the captcha" buttons for a Search Console address that was a 404 with no captcha on it. The owner answered: "it was not capture - just broken link". Nothing loaded the page before the message went out. The only wording was about a captcha, Done told the agent "the owner cleared the check" either way, and a tap 65 s after the 15-minute expiry was a dead end.

- **`connect-request --challenge` loads the page first**, as the asking seat, with a snapshot (no `--url`: the site's front page). If the page answers HTTP 4xx/5xx with no check on it, has an error title ("Page not found", "Error 404"), or does not load, the command fails and names what it saw. Nobody is messaged and no request is stored. A 403 that IS a check (Cloudflare's "Just a moment...") is still sent.
- **Captcha words only when the box saw a check.** The check is found from the interstitial the load waited on, the page title, or the site's challenge marker on the document. When none is found, the owner reads "<agent> … needs you to take over" with "What to do: <reason>". The Open button and the rails are the same. The tap's answer carries `check=0|1`, so the Telegram plugin's link message can match.
- **Done reads the page back.** After the browser is handed back, it is read once more. The verdict gives its title, its address, its HTTP status and whether a check is still detected (`check=still|none|unknown`), and never says the check was cleared.
- **A late tap gets a fresh button.** A tap by the paired owner up to two hours after the button expired sends that owner a fresh button with the same ask ("The last button expired, so here is a fresh one."). The expired code still binds nothing. After two hours, and for anyone else, the old refusal stands.
- **The look is bounded.** It gets 105 s before the ask, which fits a Cloudflare wait inside an agent's 2-minute command, and 60 s at Done, inside the plugin's 150 s for the whole Done. A look that runs out of time is not an answer about the page. Before the ask, it is sent as before, in captcha words. At Done, it is "not known".
- Snapshot payloads (the cold driver and the served session) carry the document's `http_status`.

Arms P1–P7 and L1–L4, plus C3, C7 and C16 updated, in `tests/browser_connect_request_unit.sh`. P1 is the negative control: on the 1.49.0 tree the stub logs a sendMessage for the 404.

### Added — a box agent can attach a file when the browser's file chooser will not take the path: the file is dropped on the page (DIVE-6704), 1.49.0

On chill-gorge (Chrome 154), the `upload{x,y,path}` step failed for every path with "no such file, or a folder", so a box agent could not open a pull request with files on GitHub. main's triage found the path typed into the chooser exactly right; it was the Open that never took. CI's Chrome 155 passes the same step, so the chooser's behaviour depends on the box and cannot be relied on.

- **New input step `drop{x,y,path}`**: drags the file onto x,y and drops it, the way a person drags one in from a file manager (XDND, `lib/x11.cjs` `dropFile`). No dialog is involved. An `<input type=file>` at the point takes the file; a site's "drag files here" area uploads it. The page gets a trusted drop, and the browser reads the file itself.
- **`upload` falls back to the drop.** When the chooser is still open after Open, it is closed (Escape) and the same file is dropped on the same point. The step says which way the file went, and fails by name only when the drop does not take either.
- A drop on a spot that takes no file makes Chrome open the file in the tab. The step says so by name and is not called attached.
- The path gets the same check as an upload: an absolute path to a regular file the calling seat can read, checked by the CLI as the caller, with an `input-upload` audit row.
- `FIVEDIVE_BROWSER_CHOOSER_OPEN_KEY` sets the key that presses the chooser's Open (default `alt+o`). The harness uses a key that does nothing, so it can grade the fallback with a real chooser that stays open.

Arms K5 in `tests/browser_input_drive_unit.sh` (a fake browser speaking XDND, on a bare Xvfb) and L14 (live Chrome: a drop onto a file input, an upload whose chooser does not take the path, a drop on a block that takes no file).

### Changed — a matched `--expect` is the check: the agent moves on instead of re-opening the page (DIVE-6694), 1.48.1

In the 2026-10-21 browser bench (Haiku 5.5, 1.48.0), the "save a note after the button moved" task took 49.9 s and 49.5 s in two of three runs and 21.5 s in the third. In the slow two, the agent saved, `--expect` matched, and it then re-opened the report to confirm a note that page does not show. That re-check is most of the 6.5 s median gap to OpenClaw.

- `use-browser` step 3 (Verify) now says a matched `--expect` IS the check: report and move on, no re-open, re-read or re-shot. Look again only when no `--expect` was used or it did not match, and expect the words that prove the job: the saved value when the page shows it, else the page's own success message.
- The two "From real jobs" lines that told the agent to read the record back and look at the screenshot after every submit now apply when no `--expect` covered it, so they no longer order the re-check the Verify step rules out.
- The hidden-markup rule (DIVE-6651) is unchanged. Skill text only; no code moved.

### Added — a phone at the login link sees the site's phone layout, not a shrunken desktop (DIVE-6646), 1.48.0

On a phone, the login-link viewer drew the box's whole 1280x800 browser into a 390-px page, about 0.3 scale, so every field and button was a third of its size. lodar, 2026-10-21: "if user is on the phone its almost impossible to make actions on our browser/viewer".

- The viewer page sends its own size with the redeem. A page under 600 CSS px wide gets the browser WINDOW resized to that size for the length of the view (`lib/viewer-fit.cjs`, a ConfigureWindow on the X display). The site sees a phone-wide window and uses its own phone layout, and the page draws that corner of the screen scaled to the phone's width, about 1:1. A desktop page gets nothing and the whole screen, as before.
- The window is resized, not emulated over CDP, because the login view and input mode are plain Chrome with no CDP channel by design (DIVE-5203, DIVE-5287). The user agent is never changed, so there is nothing to put back there.
- The window gets its exact geometry back when the view ends: a holder started at redeem restores it when x11vnc exits (the person closed the page), and the viewer's stop restores it on Done, revoke, a new viewer or `serve --stop`. Whichever comes first renames the state file to claim it, so it is restored once.
- `viewer-redeem` takes `--client=<W>x<H>` and prints `fit=` and `screen=` when it fitted the window. The self-hosted login-link server passes both through. The viewer on a hosted box is drawn by the box relay, which still sends no size; until it does, it gets the desktop view as before.

Arms U, B and L in `tests/browser_viewer_fit_unit.sh` (live on the runner's Xvfb and Chrome, screens kept as an artifact), and P1–P5 in `tests/browser_login_link_unit.sh`.

### Fixed — `act --expect` no longer says `verified` from hidden page markup (DIVE-6651), 1.47.1

On 2026-10-19 a seat recorded Google Search Console indexing requests as done when none had been made. `act --expect='Indexing requested'` printed `verified` while the screen said "Oops! Something went wrong … We had a problem submitting your indexing request". The match came from `page.html`, the raw document, which keeps a hidden `<span>Indexing requested</span>` template on the page.

- `--expect` is graded against what a person can read: the page's rendered text (toasts and live regions still included, so a "Message sent" that shows for a moment still counts, DIVE-4983), the title and the url. Text only in hidden markup gives NOT VERIFIED, exit 1.
- The executor's `--expect-wait` poll tests the same three, so a hidden match no longer ends the wait early and ships the wrong moment.
- Known and left alone: `page.md` (Defuddle) can still print hidden text and drop an alert dialog. `run`'s adapter verify still reads the document it fetches.

Arms V1–V6 in `tests/browser_act_expect_visible_unit.sh`; the negative control (V1) reads `verified` on 1.47.0.

### Fixed — `read` keeps a page's facts tables, and the loop loses three waits (DIVE-6582), 1.47.0

The DIVE-6491 benchmark (2026-10-20, Haiku 5.5 on every arm) scored 5dive 9 of 12 against 12 of 12 for Claude in Chrome and OpenClaw, and 5dive was the slowest arm (median 43 s). All three misses were R1, the Wikipedia facts task: `read` ran Defuddle, a readability extractor, and it dropped the infobox, so "Initial release 8 July 1996" was in none of 5dive's reads and the agent took 1997 or 1989 from the history text.

- `read` (and every page.md) now reads the page's label/value tables before Defuddle runs and puts them at the top as `- label: value` lines under "Facts on the page", with `facts[]` in `--json`. A table counts when its rows are mostly one label cell and one value cell: a Wikipedia infobox, a shop's spec table, a profile card. A data grid, a navigation box and a table Defuddle already kept are left alone. Footnote markers are dropped, and a line break in a cell becomes "; ". OpenClaw's read (the page's innerText, every table kept) is what showed the gap; no OpenClaw code is used.
- A bare `status` probes its sites three at a time instead of one after another (`FIVEDIVE_BROWSER_STATUS_JOBS`), and still prints them in order. On the bench seat's eight sites it took about 50 s, and the agent ran it in 3 of the 6 slow attempts.
- `snapshot` and `act` print a small page's text and refs under the artifact directory (up to 4000 characters and 60 refs; `FIVEDIVE_BROWSER_INLINE_MD_MAX`, `FIVEDIVE_BROWSER_INLINE_REFS_MAX`). Every bench attempt followed each of them with a `cat page.md tree.json`.
- The use-browser skill says to start with the verb (no `status` before a public page), to take facts from the top of a read, and to grep the saved page.md instead of reading a page again.

Arms F, N, S, P, I and Q in `tests/browser_read_tables_unit.sh`; 13 of the 28 fail on 1.46.1.

### Fixed — Connect goes to the seat's owner only, and only the owner can tap it (DIVE-6518), 1.46.1

On 2026-10-19 lodar reported that a customer's ceo seat sent "ceo asks you to log in to google.com … Tap Connect" to both people allowed to message its bot. `connect-request` sent the message to every id in `allowFrom`, and the tap check accepted any of them, so the second person could tap Connect and get the one-time link into the browser on the owner's box, where the owner's logged-in sessions are.

The owner set is now `access.owners` (the first id paired) that are still in `allowFrom`, private chats only, read once by `_tg_owner_ids`. The login, captcha and take-over requests, the SSH steps of a handoff on a box with no web front, and the tap and Done checks all use it. A tap from anyone else in `allowFrom` is refused with "only this seat's paired owner can use that button". A pairing too old to have an `owners` record keeps today's behaviour: everyone in `allowFrom`. Arms O1–O8 in `tests/browser_connect_request_unit.sh` cover it, and seven of them fail on 1.46.0.

### Fixed — an act follows the popup a click opens, and an act's capture says its browser mode (DIVE-6392), 1.46.0

Round 8 of the Google sign-up benchmark (cic-arm-a, 1.45.0): Gamma's page loaded with no challenge,
then "Continue with Google" showed pressed and nothing came into view, on two attempts. Google's
chooser opens in a popup window, and both step loops kept acting on, and re-reading, the page they
started on. The act's `page.meta.json` also had no `browser_mode`, so nobody could tell whether the
click ran headed.

- Both step loops follow a popup (`window.open`, a `target=_blank` link) that a click or a key press
  opens: the steps after it act in it, and the re-read (`page.png`, `page.html`, the refs) is of it.
  When it closes, the page that opened it is back in view. Each change is a line in the act's output
  (`a popup opened: <host>, now in view`), and `--json` and `page.meta.json` carry `popup`. The wait
  for a popup is paid only after a click or a press, and ends as soon as one arrives
  (`FIVEDIVE_BROWSER_POPUP_WAIT_MS`, default 1000).
- A served browser keeps the popup between acts: an act with no URL, and an act, `snapshot` or `tree`
  on a URL of the popup's site, go to the popup, and its own URL is not reloaded. Any other URL goes to the main tab as
  before. A cold act's browser closes with the act, and the output says the popup closed with it.
- The popup goes through the same guards as any page: Google's sign-in stops (no saved account, a
  password, a code) apply in it, and a "Just a moment..." in it is watched, never clicked.
- `browser_mode` (headed or headless) is recorded on an act's `page.meta.json` and `--json`, and on a
  snapshot's `page.meta.json`. A served browser records `headed`.

### Fixed — the agent's page loads run headed, so Cloudflare stops judging the browser mode (DIVE-6371), 1.45.0

lodar, 2026-10-16, on exact-swallow: the agent's `snapshot` of a Cloudflare site stopped at "Just a
moment..." for its whole 30 s wait, and the owner's viewer on the same box and the same IP loaded the
page with no check. The agent's load was headless Chrome in the public profile; the viewer was headed.
Cloudflare challenges headless Chrome and lets a headed one through, so the cause was the browser
mode, not the IP.

- The cold executor (`snapshot`, `tree`, `act`, `run`, `totp` with no served browser) now runs a
  HEADED Chrome on an Xvfb of its own: Xvfb picks the display (`-displayfd`), listens on no TCP port,
  and is killed when the run ends (`-terminate` also ends it if the run is killed). Both executors
  also launch with `--disable-blink-features=AutomationControlled`, so `navigator.webdriver` no
  longer marks the page as automated. A box with no Xvfb (or `FIVEDIVE_BROWSER_HEADLESS=1`) still
  runs headless, says so on stderr, and a challenge it meets is named in the STOP as a headless load.
- `--wait-for` behind a challenge that never cleared is no longer reported as "a session daemon from
  before --wait-for existed". The executor says it skipped the wait for the challenge
  (`wait_for.skipped: "challenge"`), and a cold snapshot never blames a daemon.
- A STOP on a public-profile load now says which profile the next load uses: the owner clears the
  check in the box's browser for the host, and after their Done the same URL routes to that profile
  (where the clearance is kept), not back to the public one.
- A text field that changes role when it is focused is re-found as the same field. Measured in a
  headed Chrome: Wikipedia's search box is a `searchbox` until it is focused, then its typeahead
  mounts and it reads `combobox`. A step whose ref missed now tries the same name and `#n` under
  the other text-field roles before asking reflex, and only when exactly one matches.
- `read` and `shot` with no served browser still use one-shot headless Chrome (`--dump-dom`,
  `--screenshot`); a Cloudflare page read that way is still a headless load.

### Added — Claude in Chrome for an agent, opt-in: one sign-in and one Authorize tap on the owner's phone (DIVE-6345), 1.44.0

lodar, 2026-10-15: make Claude in Chrome onboarding less painful. The 10-14 head-to-head took 96
minutes, three claude.ai sign-ins, four captchas and a hand-built remote screen.

- `5dive browser claude connect` opens claude.ai in this agent's own plain Chrome and hands that
  live window to the owner (the existing handoff). It also starts the agent's own `claude auth
  login` with `$BROWSER` pointed at that Chrome: the approval link calls back to localhost on the
  same box, so one Authorize tap saves the login and nobody pastes a code. `--wait` waits for Done
  and checks the login; `status` shows each piece.
- `sudo 5dive browser claude enable|disable` adds or removes the extension in the box's Chrome
  policy, next to uBlock Origin Lite. The policy blocks every other extension, so this is the only
  way in. The nightly converge keeps it from `/var/lib/5dive/browser/claude-ext/enabled`.
- claude.ai is an input-mode site (plain Chrome, because the automated launch disables
  extensions), and every input-mode Chrome now starts with the three flags that keep a background
  tab painting. On 10-14 a background tab hung Claude in Chrome's screenshots for 30 s.
- `~/.config/google-chrome` is linked to that profile, because that is the only place Claude Code
  looks for the extension and writes its native host. An existing directory there is left alone,
  with a warning.
- Routing: when the agent has it connected, the sign-in stops (a sign-in redirect or form, and
  Google's hard stops) start with "This agent has Claude in Chrome: finish THIS sign-in step
  there…". Otherwise they read as before. The use-browser skill has one line on it, and the
  connect-site skill has the flow.

### Fixed — round 6's mid-form drops: an act keeps the seat's own login open, and "Just a moment…" is watched for 90 s (DIVE-6334), 1.43.0

Round 6 of the Google sign-up benchmark (1.42.1, cic-arm-a) reached 4 of 6, but two sign-ups
dropped mid-form and Gamma still stopped at Cloudflare.

- **An act keeps the page on the seat's own login.** Before this, an act on a logged-in site
  ran in a one-off Chrome that closed when the act returned. That broke two flows:
  - Calendly: after "Continue with Google" the hand-back said "carry on in this same browser,
    with no URL". The next act with no URL was refused with "no served calendly.com browser
    holding a page", which the agent reported as a lost lease.
  - Pitch: each act checked the login in a separate cold headless Chrome. On Pitch's
    onboarding pages that check hung to its 38 s cap 7 times across two runs ("probe timed
    out … Refusing"). Every retry after a 15–20 s sleep went through.

  The public profile already kept its page this way (DIVE-5817). An act on the seat's own
  login now does the same: the first act starts a served browser on the act's page, later
  acts land in it, and the login check runs in a tab of that browser. The kept browser is
  **private** to the seat. It uses the in-profile 0700 socket, with no broker and no box
  offer, so an act never widens who can use a login. An explicit `serve` replaces it and
  shares the login as before. It is not used for a box login (always served already), a
  group's shared login, or an input-mode site. The idle sweep stops it.
  `FIVEDIVE_BROWSER_ACT_KEEP=0` turns it off.
- **"Just a moment…" is watched for up to 90 s, not 30 s** (`FIVEDIVE_BROWSER_INTERSTITIAL_WAIT_MS`).
  The wait still ends at the first look where the challenge has gone, still never clicks, and
  the STOP after it still hands the page to the owner (`connect-request --challenge`). Measured
  2026-10-15: a plain Chrome on the CI box (also a datacenter IP) was never shown the challenge
  on gamma.app/signup, so it loaded straight away. Round 6's challenge therefore came from
  cic-arm-a's IP or from the automated browser, not from a slow clear. The longer wait may
  not get past Gamma; the handoff is what does.

### Fixed — a probe no longer leaves a Chrome cache in ~/.cache each time it checks the browser (DIVE-6327), 1.42.1

Each box running the plugin was filling its disk by about 0.6G a day. chill-gorge had 473
`~/.cache/tmp.*` dirs (3.1G), and they were most of the reason that box got down to 4% free.
Chrome on Linux stores a profile's disk cache under `$XDG_CACHE_HOME` whenever the profile
sits inside `$XDG_CONFIG_HOME`. Since 1.32.3 every launch set `XDG_CONFIG_HOME` to its own
per-launch dir, which is also where `mktemp -d` puts the plugin's throwaway profiles. So each
throwaway launch (the probe's about:blank check after a page fails, `capture`'s signed-out read)
wrote its cache to `~/.cache/tmp.X`, and removing the profile never removed it.

- The per-launch crash dir is now `<per-launch dir>/.config`. No throwaway profile is inside
  it, so Chrome keeps the cache in the profile and it is removed along with the profile.
- On startup the plugin also removes the caches older versions left behind. It only removes
  a dir that is the seat's own, has a `tmp.XXXXXXXXXX` or Playwright temp-profile name, holds
  nothing but `Default/` with Chrome cache dirs in it, and has not changed for an hour.
  Anything else in the cache home is left alone.

### Fixed — round 5's two stops: "Just a moment…" at first sight, a sign-up's terms step read as a sign-in (DIVE-6317), 1.42.0

Round 5 of the Claude in Chrome head-to-head (1.41.0) scored 3 of 6 Google sign-ups. Two of the
misses were ours:

- **Cloudflare's "Just a moment…" is watched before it is a stop.** snapshot, read on a served
  browser, and every act goto now keep the page open for up to 30 s
  (`FIVEDIVE_BROWSER_INTERSTITIAL_WAIT_MS`) while its title is a self-clearing interstitial ("Just a
  moment", "Checking your browser"), and go on as soon as it clears. A `--wait-for` behind one that
  never cleared is skipped, and the STOP then says how long the browser watched it and that a
  reload starts the check over. Blocks ("Attention Required", "Access denied") are not waited on,
  and nothing is ever clicked. Round 5's Gamma page did NOT clear within 30 s in the same load
  (its own `--wait-for` held it that long), so this does not by itself get past Gamma.
- **A sign-up's own terms step is handed back.** pitch.com sends a new Google account to
  login.pitch.com/consent-and-privacy, one "I agree to the Terms of Use…" box and Continue. Its
  `login.` host made the generic URL guard refuse it as a sign-in, and the agent told the owner to
  log in. A page with a visible box next to words agreeing to terms or a privacy policy, and no
  password box, code box or robot check, is now handed back with a note to tick it and continue.
  The skill says the same, and that a sign-up's required workspace name takes a neutral default
  and a stale session for another account is signed out, without asking.

### Fixed — round 3's sign-up misses: the consent's detail list, a lost chooser, a host for a profile (DIVE-6247), 1.41.0

Round 3 of the Claude in Chrome head-to-head (1.40.0) still scored 0 of 6 Google sign-ups
(marketing/reddit/2026-10-14-cic-vs-5dive-browser.md, round 3 verdict item 3). Four misses were ours:

- **A consent is judged on its top-level scope lines only.** Every scope on Google's consent has
  an expandable detail block ("This app wants permission to:"), and the basic profile scope's lists
  "See your gender / See your preferred languages". 1.40.0 read "gender" there as wider access and
  asked the owner on Tally's and Pitch's plain profile + email + openid consent. The detail blocks
  are dropped now; a calendar, contacts or Drive scope is a top-level line of its own, so
  Calendly's consent still asks. A block that never closes is kept (the stricter reading).
- **A sign-up's page, named again, carries on in its own browser.** The agent named the chooser it
  saw by its URL, with the two-kilobyte query cut or gone. A URL picks its profile by host, so
  Whimsical's chooser opened cold in the google.com browser (Google's 400) and Coda's pick lost
  Google's continue (myaccount.google.com). Each act or snapshot now writes down the page it left
  (`.5dive-last-page` in the seat's store), and `act <url>` for that page, within 15 minutes and
  while that browser is served, carries on there with no reload. On a sign-in page "that page"
  includes the same URL with its query cut; anywhere else the URL must match exactly.
- **Google's own error page is an error, not an empty chooser.** "400. That's an error." at the
  chooser's path read as "no saved account, only Use another account". It now stops with exit 76
  and says to start again from the site's own Google button.
- **A provider button that says just "Google" is the Google button.** coda.io's sign-up lands on
  id.superhuman.com, with buttons named Google, Microsoft and Apple; it is now handed back for that
  one click, like "Continue with Google", unless a password box, code box or robot check is on it.
- **A host named for a profile uses the login that answers for it.** `mail.google.com` had "no
  profile" (round 3 R9) although the google.com login renders every google.com subdomain. A name
  with no profile of its own that exactly one connected login answers for now means that login
  (page verbs and `status`), and says so.

### Fixed — four guards that stopped round 2's Google sign-ups for nothing (DIVE-6241), 1.40.0

lodar, 2026-10-14: "lets fix our browser again and rerun test only for our browser". Round 2 of the
Claude in Chrome head-to-head: ours 0 of 6 Google sign-ups, and four of the six misses were our own
guards (marketing/reddit/2026-10-14-cic-vs-5dive-browser.md, findings 1, 3, 4, 6).

- **A consent screen is judged on the scopes Google lists, not on the whole screen.** Coda's
  consent asks for profile, email and openid only, but its app is named "Superhuman Docs", and
  "docs" is a Drive word. The words are now read only in the list ("This will allow <app> to:" down
  to the "By clicking Allow" footer), with every spelling of the app's name taken out. A hidden
  block now drops with everything nested in it; the old pattern stopped at the first closing tag
  and could leak hidden text onto the "screen", or drop visible text after a hidden block that never
  closed. Calendar, contacts and Drive scopes still ask the owner, and so does a box to tick per
  permission or a wider `scope=` in the URL. Whimsical's page HTML was not kept, so its exact
  trigger is not known; its screen text now passes, and so do the two hidden-markup shapes that
  could have caused it.
- **The default challenge marker names a candidate, and the page decides** (`lib/page-check.cjs`).
  tally.so read as "presenting a security challenge" because its front page carries
  `login.two-factor-step.title` in script data. A challenge now needs something a person would see:
  a robot widget or frame not marked invisible, a challenge title, a one-time-code box, or a
  challenge URL. An adapter's own `challenge_when_dom_matches` still decides alone, and with no node
  the marker decides as before.
- **A sign-up that lands on the site's own login page is handed back when that page offers
  "Continue with Google"** and shows no password box, no code box and no robot check (pitch.com's
  Sign up goes to auth.pitch.com/login). It says it is a sign-in page, for the Google button only.
  Any of those three and the refusal stands; Google's own pages after the click are judged by
  `lib/google-signin.cjs` as before.
- The install path (`5dive plugin add browser` installed the registry's 1.32.0 mirror) is fixed in
  the CLI, 5dive-ai/5dive (DIVE-6241).

Graded by `tests/browser_page_check_unit.sh` (25 checks on real tally.so and auth.pitch.com captures,
trimmed, in `tests/fixtures/dive-6241/`), 14 more checks in `tests/browser_google_signin_unit.sh`
(7 fail on 1.39.0), and T32m in `tests/browser_plugin_unit.sh`, which runs each act through
`bin/browser` on this tree and on 1.39.0, with negative checks that still stop: a robot check, a
two-factor code, a password box, a code box and a login page with no Google button. T48i shows the page check
also reads Reddit's invisible reCAPTCHA (DIVE-5285's case) as no challenge with no adapter marker, and still stops
at "Prove your humanity".

### Changed — the agent may pick a saved Google account on a sign-up, and still stops at passwords and robot checks (DIVE-6228), 1.39.0

lodar, 2026-10-14: "let the agent pick an already-saved Google account, but still stop at passwords
and robot checks". Round 1 of the Claude in Chrome head-to-head (DIVE-6214) stopped 5dive-browser
one click short on 6 of 6 "Sign up with Google" tasks: the generic sign-in guard read Google's
account chooser as a sign-in form. It was not even consistent: that guard only runs when the
site's own front page left the login unconfirmed, so Jamie's chooser passed on one try and was
refused on the next.

- **`lib/google-signin.cjs` answers each Google sign-in page from the page alone** (URL and HTML),
  for every site, before the generic guard. Allowed: the account chooser listing a signed-in saved
  account, the "Sign in to <app> with Google / Continue as …" confirm, and a consent screen for basic
  profile and email only. Stopped (exit 75): a password field, a verification code or any 2-step
  prompt, a robot check, adding an account (Google's email box, or a chooser with no signed-in
  account), Google refusing the browser, and any accounts.google.com page it does not recognise.
  Asked (exit 73): a consent screen wanting more than basic profile and email (calendar, contacts,
  Drive, a box per extra permission, a wider `scope=`), and Google's unverified-app warning.
- **Both step loops ask it BEFORE each step on a Google page**, so a password is never typed and a
  wider grant is never clicked, whatever the steps say. A `goto` is not checked: leaving is never
  the danger.
- Harness: `tests/browser_google_signin_unit.sh` (the classifier, 26 arms) and T32g in
  `browser_plugin_unit.sh`, which runs each act arm on this tree and on the pre-fix commit (30ca244) and names both.

### Added — opt-in login links for a self-hosted box (DIVE-6219), 1.38.0

lodar, 2026-10-14: "should it be a free option for oss 5dive cli since we dont ship domains on oss
5dive?", then "yes it user opts in", "yes can give user options" and "paid 5dive users have no such
problem so dont break what works". A self-hosted box had no domain and no relay, so an owner's
Connect tap there could only fail at "the relay did not accept the login link".

- **`sudo 5dive browser login-link enable --via=ip|domain|sslip|proxy`** turns it on. With no
  `--via` it lists the choices, each with its trade-off from the row's safety review. `ip` is
  recommended: a Let's Encrypt certificate for the box's own IP (short-lived profile, Caddy 2.11+),
  so no third party is in the login path. `sslip` is a fallback (its operator could redirect the
  name; its shared certificate quota fails at random). `proxy` is for an HTTPS front the owner
  already runs, such as Tailscale Funnel behind NAT. A Cloudflare quick tunnel is refused by name,
  because Cloudflare ends the TLS. `status` and `disable` complete the verb.
- **What it installs:** this plugin's own small server (`lib/login-link-server.py`, standard library
  only, not shelld) on `127.0.0.1:3111`, run as the box seat, and Caddy from its signed apt source as
  the HTTPS front. The front forwards `/browser/viewer/*` and nothing else: every other path is a
  404, and Caddy's admin endpoint is off. The page redeems nothing on GET (a link preview cannot
  spend the link), a redeem must come from the page on the link's own origin, the nonce reaches
  `viewer-redeem` on stdin as before, the websocket token is one-use, and neither the nonce nor the
  password is ever logged. `enable` grades a real certificate before it says on, and turns itself
  off again if there is none after two minutes.
- **A hosted box is unchanged.** With `FIVE_DOMAIN` set the link host is `FIVE_DOMAIN` and the bind
  goes to shelld, even with a login-link config planted on the box. `login-link` there prints one
  line and refuses `enable`, and the plugin's usage never shows the option. A hosted relay's refusal
  keeps its exact words; a self-hosted one now names `sudo 5dive browser login-link`.
- **With it on,** `handoff` on a self-hosted box sends the same Connect button and link a hosted box
  does, instead of the SSH steps. With it off, both behave as before.
- **Harness:** `tests/browser_login_link_unit.sh` (hosted, self-hosted off and on, the `enable`
  choices and the front's config, and the server over loopback against a fake `viewer-redeem` and a
  fake websocket bridge).

### Changed — the browser stack installs at `sudo 5dive browser setup`, never inside a hire (DIVE-6112), 1.37.0

lodar, 2026-10-12, after DIVE-6089: "realy hiring does all installs? ... is it good decision?",
then "I would add 5dive browser setup or something" and "follow our established pattern". The
install is now the explicit command a person runs to get a browser, the shape voice already has
(`sudo 5dive voice setup`): `plugin add` prints the plugin's `setup` block, and that command
installs in numbered, named steps.

- **`sudo 5dive browser setup` as root with no seat** (a fresh self-hosted box) installs what is
  missing in four steps (virtual screen and VNC, Google Chrome, Node.js 22, the pinned
  playwright-core), names each install as it starts, and ends `browser ready: agents you hire get
  a browser`, exit 0. It used to install the stack and then die "refusing to make root a browser
  seat", exit 64. No store is made for root; each hire makes its own seat's.
- **A hire installs nothing.** `agent create`/`agent import` runs setup with the seat named and
  shows only a failed setup's last line, so on a fresh box the first hire spent about two silent
  minutes installing Chrome and Node. Now a hire on a box without the stack still gets its store,
  and setup exits 69 ending in the command to run: the hire prints "this box has no browser stack
  yet (…). A hire installs nothing; run once, as root: sudo 5dive browser setup". A hosted box
  (its own converger owns the stack) and `FIVEDIVE_BROWSER_STACK=off` stay silent, exit 0.
- **The plugin's `setup` hint** names Chrome, a virtual screen, VNC and Node.js 22 instead of a
  store and "a Chrome on the box".
- Never fatal: a failed apt is a named line, every other step still runs, and the seat's store is
  still made. A box that has everything (every hosted VM) gets no apt, no npm and no new output.
- Harness: `tests/browser_setup_stack_unit.sh` now drives the three callers (root, a person from a
  seat, a hire) and two mutants: one hides the install lines, one restores the root refusal.

### Added — a self-hosted box hands the owner SSH steps to the live window, not a link (DIVE-6111), 1.36.0

lodar, 2026-10-12: "how can clicker send a link to take over if oss 5dive has not domain? just use
ip?" A hosted box's `handoff` sends a one-time link served by the box's HTTPS front. An
open-source box has no domain and no front, so there was no link to send. A bare-IP link would
have meant a public listener, so that was never the answer.

- **`5dive browser handoff <site>` on a box with no front** (no `/etc/5dive/provisioning.env`)
  starts the view on loopback for the LIVE window, the same Chrome the agent was driving. It then
  gives the owner the exact lines: `ssh -N -L 5900:127.0.0.1:<port> <user>@<box>`, the command
  that reads the one-time VNC password, and `vnc://localhost:5900`. The user and address are
  filled in when the box knows them (the one human in the sudo group, the public IPv4 on an
  interface). Otherwise the line carries a named placeholder.
- **Paired on Telegram:** the steps arrive as one message with a Done button. Done closes the view
  and hands the window back, on the seat that owns it. **Not paired:** the steps are printed.
- Nothing new listens off the box. The view binds to 127.0.0.1 only. No http(s) link is printed
  or sent. The password goes out as `sudo cat <file>`, never as its value.
- `viewer <site> --bind=local` now also says which loopback port the VNC is on (5900 only when
  5900 was free) and where its password file is. A relay mint's output is unchanged.
- The hosted path is unchanged: a box with the front still sends the Connect button and the
  one-time URL.

### Added — `sudo 5dive browser setup` installs the browser stack a self-hosted box lacks (DIVE-6089), 1.35.0

lodar, 2026-10-12: "why chrome, a virtual screen, vnc and node 22 dont come through 5dive browser
own setup?" On a self-hosted box (`install.5dive.ai` + `plugin add`) the browser needed four manual
lines before the first page: Chrome, Xvfb/x11vnc/websockify, a Node >= 20, and the pinned
playwright-core (DIVE-6085, two fresh Ubuntu 24.04 boxes).

- **`setup` now converges the box first**, then makes the store as before: Google's
  `google-chrome-stable` (chromium only as fallback), `xvfb x11vnc websockify` from apt, Node.js
  from NodeSource 22 when node is missing or older than 20, and the pinned playwright-core into
  this package with the hosted converger's exact npm flags. Each install is named on its own line.
- **Only what is missing is touched.** A box that has everything (every hosted VM) gets no apt,
  no npm and no new output. A Node >= 20 is never reinstalled, upgraded or downgraded.
- **apt only.** A box without apt-get gets the named list and nothing is installed.
- **Never fatal.** A failed install is a named line on stderr and the store is still made, so
  `agent create` (which runs setup for each new seat, DIVE-5478) never fails on it — and on a
  self-hosted box the first `agent create` inside `5dive init` installs the stack with no extra line.
- Root running `sudo 5dive browser setup` (no seat) gets the stack before the root-seat refusal.
- A Node 18 that came with Ubuntu's `npm` (whose `libnode-dev` blocks NodeSource's nodejs) has
  `libnode-dev` removed once, said out loud, and the install retried.
- The hosted path is unchanged: 5dive-api `browser-stack.sh` still installs the stack at provision
  time and nightly; `setup` makes the same choices and is a no-op after it.
- Harness: `tests/browser_setup_stack_unit.sh` (71 arms, apt/npm faked on a sandbox PATH, a
  mutant that drops the call). `FIVEDIVE_BROWSER_STACK=off` skips the step.

### Added — profile groups: Google once per group, not once per site (DIVE-6013), 1.34.0

lodar, 2026-10-11: "all signups hit fresh login by google flow". Each connected site had its own
browser profile, so Google signed in on google.com was not signed in for fireflies.ai, and every
new site's "Continue with Google" was a fresh Google sign-in — one Google often refuses in an
automated browser, so the agent stopped and asked the owner every time.

- **A group is one browser profile its sites share.** Sign in to Google once in the group and
  every site in it sees the account. Groups never share with each other: a second Google account
  is a second group.
- **New sites join the default group, Main.** Sites connected before this release keep their own
  profiles untouched; nothing is merged behind the owner's back. `group move <site> Main` moves
  one (its own profile is kept aside and `--own` brings it back), `group move --all Main` moves
  them all, and `group create Main --from=google.com` makes an existing profile the group's,
  keeping its sign-ins.
- **`5dive browser group ls|create|rename|move|default`**, with `ls --json` for the dashboard.
  A labelled account (`site_label`) is its own profile by default, and a group holds one account
  per site.
- A group is one browser: a served group answers for each of its sites (one socket, a rendezvous
  name per site), and forgetting a site in a group removes that site and its cookies, never the
  group's other sign-ins.

### Fixed — public pages: a named site with no login opens them, and an act keeps the page for the next one (DIVE-5817), 1.33.2

From the chill-gorge pass (DIVE-5733, part 3).

- **Acts on the public profile no longer start the page over.** With no served browser every
  act ran in a one-off Chrome, so a page an act left (agentsindex's 6-digit code box) was gone
  before the next act could type into it. The first act on the public profile now starts a
  served browser for it, on the act's page, and later acts land in that browser. It is this
  seat's own and holds no login; the idle sweep stops it like any served browser.
  `FIVEDIVE_BROWSER_PUBLIC_KEEP=0` turns it off. Where no session daemon can run, the act runs
  as before and says the page will not survive it.
- **A site named for one of its public pages opens in the public profile.** `act blogflock.com
  https://blogflock.com/register` on a seat with no blogflock.com login was refused "no profile
  for blogflock.com — 5dive browser auth blogflock.com" (clicker), sending for a login on a page
  that needs none. When the seat has no login for the named site, the box offers none, the name
  carries no account label and the URL is a page of that site, `read`, `shot`, `snapshot`,
  `tree`, `links` and `act` now open it in the public profile, as the URL alone would, and say
  so with the way to a login. A named account (`site_label`) is still never guessed.
- **A served browser already on the act's URL is not reloaded.** The goto `act <url>` puts in
  front of the steps is skipped when the page is exactly that URL, for any site. A goto step of
  the caller's own still reloads.

### Fixed — uploads in input mode, and worker seats can start the box's browsers again (DIVE-5740), 1.33.1

From the same chill-gorge pass (DIVE-5733, part 2).

- **A click that opens the browser's file chooser is no longer called lost.** With no window
  manager the focus fell to the root window (`0x21f` on Xvfb), so the step failed with "keyboard
  focus is not on the browser" (luna, 20 times), and the next keys were moved back to the PAGE,
  typing a file path into an ad draft. While the chooser is up it gets the keys; when it closes,
  the page gets them back.
- **New input step `upload{x,y,path}`**: clicks the upload control, types the absolute path into
  the chooser, presses the chooser's Open (alt+o) and checks the chooser closed. Not Return: in CI the
  path was typed exactly right and Return closed the chooser with no file attached. It fails by name if no chooser opens
  or the path is not taken. The path must be a regular file the calling seat can read, checked as
  that seat, and it goes on the audit log. The DOM `act` still has no upload step.
- **Worker seats keep the on-demand serve grant.** `setup` wrote the box-wide grant for the
  group of whichever seat ran it, and agent create runs setup for every new seat, so each new
  worker took the grant from the others ("no grant to start the box's browsers", luna 8,
  clicker 8). It now names the box seat's group (`claude`), unless
  `FIVEDIVE_BROWSER_AGENT_GROUP` says otherwise.
- **`press` takes a bare modifier** (`ctrl`, `shift`, `alt`, `meta`), which was refused as an
  unknown key.
- The input harness's K arms (bare Xvfb, no Chrome) now run under `INPUT_DRIVE_SKIP_LIVE=1`;
  only the L arms need Chrome.

### Added — a file an act downloads reaches the seat that asked (DIVE-5751), 1.33.0

A click on an export button (a report, audio, a CSV) used to end in "done: every step ran" and
nothing else. The file existed only as a nameless Playwright temp file in the browser owner's 0700
cache, and it was deleted when the browser closed. Found on 2026-10-06 only through `sudo find`
(a 24.6 MB m4a). A seat without sudo could not reach it at all.

- **`act` saves every download its steps start** into its artifact directory as
  `downloads/<name>` (0600) and prints `downloaded: <path> (<name>, <bytes> bytes)` after the
  verdict (`--json`: `downloads`). A file a step downloaded before a later step failed is saved
  too.
- **Both step loops** (the one-shot driver and the served browser) use one new file,
  `lib/downloads.cjs`. The served browser runs as the profile's owner, so it sends the bytes back
  over the socket in base64 chunks and the calling seat writes them, the way `snapshot` already
  works.
- **The site's suggested name is untrusted**: only the last path segment is kept, with no control
  characters and no leading dot, and a repeated name gets `-2`. A file over 100 MB
  (`FIVEDIVE_BROWSER_DOWNLOAD_MAX_MB`) or still downloading after 2 minutes
  (`FIVEDIVE_BROWSER_DOWNLOAD_WAIT_MS`) is named on stderr with the reason and not saved.

Harness: `tests/browser_act_download_unit.sh` (lib arms, cold and served `act` through the real
`bin/browser`, and a live arm against a local page in real Chrome on CI).

### Fixed — a browser seat that waits really waits, and a screenshot lands where the seat can write (DIVE-5733), 1.32.4

On the distribution box (chill-gorge, 2026-10-03 to 10-07) the Codex seat lost 23 turns to "busy:
held by claude on behalf of agent-luna" and 9 screenshots to "answered without an image".

- **`shot` / `snapshot` on an input-mode site honour `--wait`.** They passed "do not wait" to the
  lease whatever the flags said, so the refusal that says "Wait for it with --wait" was refused
  again at once. `--lease-wait=<seconds>` now sets the wait on every input verb (on these two,
  `--wait=<n>` stays the settle in ms).
- **A refusal says when the holder is the caller's own seat**: an earlier call whose caller stopped
  waiting while it was still typing, which frees when it ends. Add `--wait` to queue behind it.
- **A screenshot with no `--out` no longer fails in a directory the seat cannot write.** It goes to
  the seat's `.read-artifacts/shots/` and says so; an explicit `--out` there is refused as the
  permission problem it is, never "answered without an image".

Not in this release (DIVE-5733's other findings, filed on): the keyboard focus lost when a site
opens the OS file picker in input mode, worker seats that cannot open a site themselves, and the
blank screenshots on a freshly set-up seat.

Harness: `tests/browser_input_drive_unit.sh` R12/R13, 10 arms. 8 are red at base. The other 2 hold at base too: a busy shot is refused (69), and so is a non-numeric wait (64).

### Fixed — a connected site serves on every seat, whatever its name or its ~/.config (DIVE-5638), 1.32.3

On crystal-grove (2026-10-05) an owner connected instagram.com and every serve of the box seat's
profile then died `chrome exited immediately (status 133)` — `chrome_crashpad_handler: --database is
required` — while on seat `agent-diveteam-marcus` every launch died `Socket path too long`. The hired
agent could not use the site and told the client to export by hand.

- **Chrome's crash dir is the launch's own.** Each launch's private TMPDIR (DIVE-5190) is now also
  its `XDG_CONFIG_HOME`, so crashpad never depends on `$HOME/.config` — which can be root's
  (DIVE-5199) or hold a `google-chrome` another seat created while the variable was shared. The
  session daemon and the driver keep that value (it is named twice, so they can tell it from the
  shared one, which they still drop). With no private dir the DIVE-4587 behaviour stands.
- **The per-launch root moved to `/tmp/.5dive-browser-<uid>`.** Under `$HOME/.cache` Chrome's
  `SingletonSocket` path passed the 107-character unix limit for a long seat name; the new root
  keeps it under ~105 for any uid, pid and start time. A root too long for the socket is not used.
  Dirs an older version left under `$HOME/.cache/5dive-browser/tmp` are still reaped.
- **Done reports the site's verdict.** `_connect done` took `status`'s last line, which on a broken
  box is a reproducer command, so the agent's channel got `google-chrome --headless …` instead of
  `BROKEN (… why)`. It now takes the site's own line.
- Harness: `tests/browser_launch_env_unit.sh` (29 arms, 16 red at 1.32.2) and connect-request D7.

### Fixed — two serves of one site no longer leave a browser nothing tracks (DIVE-5528), 1.32.2

On hale-hawk (2026-10-04) a partner cabinet retried a Connect that the API's proxy had cut at 30 s
while the first was still starting on the box. Both `serve`s read "not running" and launched. The
loser's daemon found the profile taken ("Opening in existing browser session"), its plain-Chrome
fallback handed off and exited 0, and its failure path removed the WINNER's pidfile. The winner's
browser kept the profile with nothing pointing at it: `served` listed nothing, a stop had nothing to
stop, and every later serve of two sites failed with "chrome exited immediately".

- **One start at a time per site.** `serve` takes `<profile>/.5dive-serve.lock` (flock, 120 s,
  `FIVEDIVE_BROWSER_SERVE_LOCK_WAIT`) before it reads "is it running", so the second serve waits and
  then answers "already serving". `_tmp_exec` closes the lock fd before exec: a daemon that lives
  for hours must not hold every later serve of its site.
- **A session daemon no pidfile names is stopped.** Under the lock, with nothing running per the
  pidfile, a profile whose SingletonLock holder is the child of `session-daemon serve <this dir>` is
  the race's leftover. The daemon gets SIGTERM (it closes the context, which writes the profile
  out), then its Xvfb goes, and the serve proceeds. Any other holder (a person's plain Chrome, a
  probe) is never touched. This is what heals a box already stuck this way, on its next connect.
- **A lock wait that runs out refuses** (exit 69, "another start of <site> is still running"). It
  never goes on without the lock: that is the race itself, and the reap would stop the other serve's
  daemon mid-start. With no `flock` on the box nothing is reaped.
- `tests/browser_serve_race_unit.sh`: R1–R5, 16 arms pass; on 1.32.1, 6 fail (R1: the second serve
  started its own daemon; R3: the untracked daemon blocks every serve), and on the first cut of this
  fix R5's 3 fail (the timed-out serve went on and reaped the live daemon).

### Fixed — input mode types a whole Chinese (or any non-Latin) message, not the first 18 distinct characters (DIVE-5433), 1.32.1

On chill-gorge (2026-10-03 03:21Z) Clicker typed a lodar-approved Chinese DM into Telegram Web in input
mode and it stopped after '服务器上'. A character the keyboard has no key for is typed on a spare
keycode bound to it for the moment. Xvfb's keymap has 18 spare keycodes, and 1.32.0 bound one per
distinct character and never released it, so the 19th distinct character threw "no spare key" and
the act ended with the text cut short. Bindings lived on the X server, so a restarted daemon on the
same display found no spare keys at all.

- **Spare keys are recycled, least recently used first** (`lib/x11.cjs` `keyFor`). A key is rebound
  only after every other spare has been used since, so the page has long read the character it
  carried. A character already on a key is reused without a rebind.
- **A new connection reclaims keys an earlier one bound** (a single Unicode keysym and nothing else),
  so a daemon restart on a live display types on.
- `tests/browser_input_drive_unit.sh`: K1–K3 on a bare Xvfb (43 distinct characters on 18 spare
  keys; the keys left bound are the newest 18; a new connection reclaims them), 3 pass, all 3 red
  on 1.32.0 (K1 fails at the 19th character, as on chill-gorge). L12 types the Chinese sentence
  into live Chrome and reads it back whole. New probe `tests/x11_keys.cjs` reads the map directly.

### Added — a hired agent uses a site the owner just connected, with no admin step (DIVE-5389), 1.32.0

On chill-gorge (2026-10-02) lodar connected discord.com and tapped Done. Clicker, a hired seat that
uses the owner's logins through the broker, was refused until head ran a box-local serve script by
hand; devhunt.org went the same way on 09-30 (DIVE-5242). Done is viewer-revoke, `serve --stop`,
status, so after every Connect nothing holds the profile, and a brokered seat could only be told
to ask somebody.

- **A brokered verb starts the box's browser for that site itself.** When the box offers the login
  and nothing serves it, `_broker_ready` (every brokered verb, input or CDP) runs
  `sudo -n /usr/local/bin/5dive browser _serve-offered` with the site on stdin, then carries on.
  The seat sees one line on stderr saying the browser was started.
- **`_serve-offered` (root)** takes exactly one site and no flags. It reads the caller from
  SUDO_UID, never from input. It serves only a site the box offers to a seat that is not the owner
  and has no login of its own (DIVE-4813's three box facts). It runs plain `serve <site>` as the
  owner and nothing else: no stop, auth, forget or profile creation. One start runs at a time per
  owner, so two seats arriving together start one browser. Under systemd the browser runs in its
  own transient scope, not in the asking agent's unit. Restarting that agent does not kill a
  session other seats are using, and its ~420 MB does not count against that agent's memory limit.
- **Memory floor:** below 800 MB MemAvailable the start is refused with that reason and nothing
  starts (each served site is a Chrome of ~420 MB, and chill-gorge has 3.8 GB). Only the on-demand
  path is floored. An owner's own `serve` is not.
- **The grant:** `sudo 5dive browser setup` now writes `/etc/sudoers.d/5dive-browser`, checked by
  `visudo -c`, for the rendezvous group. That is the same group that can already drive every
  served socket. It is the one exact command with no argument wildcard. A box that has not re-run
  setup keeps the old refusal, which now also says the start was tried and why it failed.
  `FIVEDIVE_BROWSER_NO_WAKE=1` turns the start off for a seat.
- **Not chosen:** leaving the site warm-served at Done. That would hold ~420 MB per connected site
  whether or not any agent uses it.
- Harness: `tests/browser_input_drive_unit.sh` R9b–R9e, covering an input site and a CDP site
  started on demand, an already-served site left alone, the floor and its control, the no-grant
  refusal, and the root verb's refusals.

### Fixed — the Connected-sites panel says what a person reading the page would say (DIVE-5388), 1.31.0

On chill-gorge (2026-10-02) the panel said "Needs you" on reddit.com and openalternative.co
while their served browsers were signed in, "No automatic check" on 7 of 13 connected sites,
and every served site's stamp was hours old. Reddit's "prove your humanity" and Cloudflare
Turnstile meet the headless probe, not the real Chrome the session lives in. `probe-all`
skipped every served profile, and there is no adapter for most sites a customer types.

- **A served site is checked through the browser that holds it.** `probe-all` no longer skips a
  served profile that has a session daemon. A CDP daemon answers the probe in its own tab, as
  `status` already did, and now also reports the URL the page landed on. Only a served browser
  with no daemon (a plain-Chrome login view) is still `skipped: served`.
- **Input mode: the probe page's title, in a tab of its own.** A new daemon op, `title_probe`,
  opens a new tab, types the probe URL, reads the settled window title and closes the tab. It
  closes the tab only if it provably opened it. `status` asks only when nobody is driving (no
  handoff, no viewer, no lease). A challenge title gives `challenge`. A sign-in title gives
  `expired` (generic words, or `probe.logged_out_when_title_matches`, never when the probe URL is
  itself a sign-in page). `probe.logged_in_when_title_matches` gives `authenticated`. Anything
  else gives `unverifiable`, or `unknown` if it was never seen signed in. No DOM channel was added
  to input mode.
- **A bot check that meets the check is not "Needs you".** Each signed-in read is remembered in
  `<profile>/.5dive-signed-in` (`<iso> headless|served|input`). A headless challenge on a login
  last read signed in by a served or input browser stamps `unverifiable`, dated by that read, and
  exits 0. A challenge in the owner's own browser, or with no such read, is still `challenge`.
- **Every connected site gets a check.** With no adapter, `status` runs `lib/generic-login.cjs`
  over the page. It reads a Log in / Sign in / Sign up control in the header or nav, a password
  form, or a redirect to a sign-in path as signed out. It reads a header with controls and no
  sign-in as signed in. Anything else stays `unknown`. The page verbs' gate keeps its narrower
  check.
- **Re-check after Done**: `_connect_done` already runs `status` last. For an input site, which
  stays served, that is now a real check through its own window.
- Dashboard: `unverifiable` is a new stamp word in the same `<iso> <word>` shape, so the API is
  unchanged. 5dive-frontend renders it as "Can't check automatically · last seen signed in <age>".
  An older dashboard shows its default, "Not checked recently".
- Harness: `tests/browser_served_probe_unit.sh` has 48 arms, with a fake Chrome and a fake
  daemon (the real `call` client). On 1.29.2, 27 of them are red. `browser_plugin_unit.sh` T39f's
  no-adapter booking.com mutant now reads the measured logged-out header as signed out, through
  the generic check.

### Added — stuck on a captcha, the agent asks the owner and carries on (DIVE-5200 ported from the registry), 1.30.0

DIVE-5200 shipped as browser 1.24.0 in the 5dive-plugins registry copy only (5dive-plugins#140)
and never landed here, so the two copies diverged both ways: the registry had the captcha ask and
none of 1.28–1.29.2, and this repo had those and not the ask. The box converger's floor is a min
over both copies, so it was held at the registry's 1.27.0 and DIVE-5374's sign-in fix could not
reach a box installed from the registry. This release ports the ask, and the registry copy is
synced from this one byte-for-byte (DIVE-5386).

- `5dive browser connect-request <site> --challenge --url=<page>` sends the paired owner
  "<agent> is stuck on a captcha on <site>" with an Open button, on the DIVE-4992 rails (no tap,
  no bind; root mints the link and sends it as code). The page must be an http(s) page of that
  site; root re-checks it, and again at the tap and at Done.
- The browser opens on the stopped page as plain Chrome for the person. Done closes the view and
  serves the page back to the agent, which re-reads it through the profile the check was cleared
  in and carries on without a second ask. `serve --url=<page>` opens a page of the site only.
- Page verbs name the command when a render is titled like a check. 5dive still never solves a
  challenge.
- It sits next to DIVE-5287's input-mode `handoff` in the same privileged `_connect` verb:
  `request`, `challenge`, `handoff`, `tap`, `done`.
- Harness: `tests/browser_connect_request_unit.sh` gains the C1–C17 and H1–H3 arms from
  5dive-plugins 905a394 (127 pass; 27 red against the 1.29.2 binary).

### Fixed — a wedged probe Chrome can no longer hold a login's profile for hours (DIVE-5375), 1.29.2

On chill-gorge (2026-10-01 01:52Z) a status probe's headless Chrome logged "Failed to connect to
the bus" at start and never exited. It held linkedin.com's SingletonLock for 28 hours, every later
probe failed on "SingletonLock: File exists" and stamped `UNKNOWN — chrome did not load the page`,
and the dashboard read "Not checked yet". `--virtual-time-budget` bounds page time only, and the
probe's launch had no wall-clock cap.

- Every one-shot headless launch (status probe, launch check, `shot` and its DOM pass,
  `capture`) runs under `timeout -k 5 <budget + slack>` (`FIVEDIVE_BROWSER_CHROME_SLACK_S`,
  default 30 s), the shape `read` already had. `timeout` owns the process group, so Chrome's
  children are stopped with it.
- A capped probe reports `UNKNOWN (probe timed out …)`, stamps `UNKNOWN — probe timed out` and
  removes a SingletonLock that names the dead pid, so the next probe opens the profile.
- A probe that finds the profile locked by a one-shot headless Chrome (`--headless` plus
  `--dump-dom`/`--screenshot` at this `--user-data-dir`, no debugging channel) older than
  `FIVEDIVE_BROWSER_PROBE_STALE_S` (default 600 s) stops it and its children first. A viewer's or
  served browser (not headless) and the session daemon's (a debugging pipe) are never touched.
- Harness: `tests/browser_probe_timeout_unit.sh`, 19 arms with a fake Chrome that keeps the
  one-instance rule and can hang. The pre-fix tree hangs on T1 until the harness's 40 s cap
  (7 red).

### Fixed — a sign-in made through the viewer survives Done on an input-mode (or warm) browser (DIVE-5374), 1.29.1

On 2026-10-02 the owner signed in to github.com through the viewer on chill-gorge (a `drive=input`
box) and tapped Done 7 s later. The dashboard said "log in again", and no `user_session` was on
disk. DIVE-5286's wait for Chrome's cookie commit ran only for a login view (`login=1`, a
`chrome_pid` in the serve record). On an input-mode box the viewer attaches to the session
daemon's plain Chrome, which has neither, so the stop asked the daemon to go at once and the
daemon SIGTERMed Chrome about 1 s after Done. A SIGTERM drops Chrome's uncommitted batch.

- `viewer-redeem` now writes `.5dive-viewer.admitted` (`admitted_at=<epoch>`) in the profile. The
  revoke that Done runs first overwrites the ticket's state, so this record is what tells the
  stop that a person was in.
- `serve --stop` waits for the cookie commit (same `FIVEDIVE_BROWSER_COOKIE_SETTLE` cap, default
  24 s) when the serve is a login view OR a person was admitted after the serve started,
  whichever process holds the Chrome: a direct Chrome, the input-mode daemon or a warm CDP
  daemon. The wait now runs BEFORE the daemon is asked to shut down. The stop removes the record.
- Only within 60 s of the person leaving (`left_at`, written when the view is taken down — Done's
  revoke does that a second before its stop). An input-mode daemon lives for hours, and a later
  stop (the idle sweep's) must not sit out the cap for a view that ended long ago.
- An agent's own stop of a browser nobody viewed is not held.
- Harness: `tests/browser_input_drive_unit.sh` R11 (the fake daemon now commits a sign-in on a
  timer and loses it on shutdown). The pre-fix tree fails R11a and R11e. A mutant without the
  new key loses the sign-in. Also, the fake daemon now honours `shutdown` on a warm serve, as the
  real one does.

### Added — routines (`act --record`, `replay`) and `snapshot --delta`: the second run costs less (DIVE-5335), 1.29.0

(1.27.0 was held for this entry while it was in review; DIVE-5338 shipped 1.28.0 first, so it lands as 1.29.0.)

The owner asked what the trending browser-agent projects could give our browser (2026-10-01).
Two ideas, copied as ideas and not code: Stagehand's **action caching** and agent-browser's
**`snapshot --delta` / `screenshot --if-changed`**. A daily browser routine (the distribution
team's clicker, a publisher) paid the full snapshot-decide-act loop every day for the same clicks.

- **`act --record=<name>`** keeps the steps of an act that succeeded — the refs (already
  re-derivable role+name locators), the start URL and the `--expect` — and never a typed value:
  fill/type/select values become numbered slots. An act that failed, was not ready or did not
  match `--expect` is not recorded. Input mode refuses `--record` (no DOM to record).
- **`replay <site> <name> [--values=…]`** runs every recorded act as an ordinary `act` (lease,
  scope, login gate, owner's policy unchanged), in one call with no snapshot, and reports its
  model calls. A renamed element gets the executors' existing one re-pick, and a rescued step is
  written back to the routine. A miss nothing can re-pick stops on that act with the re-record
  command; a pay stop is 73 with `--from=<k> --approved=<id>` to resume.
- **`routine ls | show | forget [--from=<k>]`**.
- **A ref whose element the page replaces is found again**, in both step loops
  (`lib/aria.cjs` `onRef`). On en.wikipedia.org a `fill` on the search box loads the typeahead,
  which mounts a new input in its place, and the next `press Enter` on the same ref timed out
  ("element was detached from the DOM"): every record and replay of that routine failed. A step
  now runs in short attempts and, when its marker is gone, re-resolves the same ref and runs
  again — never after a navigation or an action that completed, never for `type`, never for a
  CSS selector, and the owner's check is read again on the element found again. "Again" is the
  same ref; else the one field of the same name in the text-field roles (Wikipedia's comes back
  a `combobox`, not a `searchbox`); else, for `press` only, the focused text field.
- **`snapshot --delta`**: refs added/removed and text lines changed since the seat's last
  snapshot of the site, and no `page.png` when under 1% of its pixels changed. Falls back to
  full on a stale baseline (30 min) or a delta longer than the page. `lib/delta.cjs` (new): a
  PNG decoder on node's zlib, no new packages.
- **Measured**: `tests/browser_routine_bench.sh`, the new `routine-bench` CI job — a fixed
  routine on en.wikipedia.org with real Chrome; it fails unless run 3 makes fewer model calls
  than run 1. The numbers are on the PR.
- **Harness**: `tests/browser_routine_delta_unit.sh` (record without values, replay with zero
  snapshot walks, self-heal write-back, miss, ls/show/forget, input-mode refusal, PNG decoder
  across all five filters, delta through the real verb) with three mutants.

**Considered, not taken** (main's teardown on the row): jev-ultrafast and browser-harness need an
open Chrome debugging port, which the session daemon deliberately does not have; browser-use's
"skills" are this same idea and its stealth is cloud-only; Playwright MCP's snapshots and
persistent profiles we already have; Skyvern is AGPL; steel-browser's anti-bot layer waits for a
count of how often box runs actually hit bot walls.

### Added — a box-level default drive mode: `config drive=input|cdp|auto` (DIVE-5338), 1.28.0

lodar, 2026-10-01: agents should browse in the owner's own plain Chrome by default, with no
automation channel, and hand that same window to the owner when a person is needed. Input mode
(DIVE-5287) did that for one site at a time; this makes it a box setting, so one box can trial it
while every other box is unchanged. (1.27.0 is DIVE-5335's, still in review.)

- **`5dive browser config`** shows the box default; **`sudo 5dive browser config
  drive=input|cdp|auto`** sets it. One root-owned file, `/var/lib/5dive/browser/drive-default`, so
  a seat cannot opt itself back into automation. `auto` removes it: the shipped default.
- **Precedence:** a site adapter's explicit `"drive"` wins (`input` or, new, `cdp`), then the box
  default, then the automated browser. The public profile is never input.
- **A proxied seat falls back, it is not refused.** Under the box default it keeps its proxy and
  the automated browser, and `serve` prints one NOTE line. An adapter's own `input` is still
  refused under a proxy (DIVE-4951), because that site works no other way.
- A site already served the other way switches on the owner's next page verb (as an adapter's
  input already did). A brokered seat follows what the owner serves (the `.offered` marker), so
  after flipping a box, re-serve its sites: `serve <site> --stop && sudo 5dive browser serve <site>`.
- **`tests/browser_input_drive_unit.sh` R10** (15 arms): the default serves an adapter-less site as
  input, routes `shot` to the screen and refuses `read` by name; an adapter's `cdp` wins; the proxy
  fallback and its note; root-only; `cdp` restores the automated browser. `INPUT_DRIVE_SKIP_LIVE=1`
  runs the routing arms without real Chrome.

### Added — the owner's authenticator seed: `run` passes an authenticator-app 2FA prompt itself (DIVE-5336), 1.26.0

lodar, 2026-10-01: a box agent should get past a two-factor login on its own instead of stalling
until a person taps a code in, and "the secret should never touch our api".

- **`5dive browser totp set|import|status|fill|forget <site>`.** `set` takes the seed (base32 or
  an `otpauth://totp/` link) from stdin only, and writes `.5dive-totp` 0600 inside the site's 0700
  profile. `sudo … totp import` moves a seed the owner pasted on the one-time secrets link
  (DIVE-5319; connector `browser-totp`, key `TOTP_<SITE>`) into the profile and removes the
  store's copy. `totp` joins the set of verbs root keeps, for `import` only.
- **`run` on a `CHALLENGE`** tries the seed first: the executor, or the warm session for a
  brokered seat, types the RFC 6238 code into the code box on the site's own host, and the
  RE-PROBE decides. No seed, no field, a foreign host, or a page that is still a challenge
  after the code: the old stop, word for word.
- **`lib/totp.cjs`** is shared by `bin/driver-playwright` (`mode: "totp"`) and
  `bin/session-daemon` (`op: "totp"`). Their result names the field, never the code.
- **`tests/browser_totp_unit.sh`** (new CI step, after `npm install` of the pinned
  playwright-core): RFC vectors, the host and field rules, the verbs, `run` with a fake driver,
  the real `sudo` import, and a LIVE arm against a local TOTP-gated site in real Chrome. That arm
  greps for the seed and every accepted code and expects 0.

### Added — input mode: agents act in plain Chrome through the screen, keyboard and mouse (DIVE-5287), 1.25.0

tiktok.com would not render for the automated browser: blank `/foryou`, no challenge, no
sign-in form, while plain Chrome on the same profile, box and IP rendered it (chill-gorge,
2026-09-30). The owner approved a mode that uses no automation channel at all, and asked that
**a person can be called in at any time, on the same window**. That is what this is: "a real
browser for agents".

- **`"drive": "input"` in an adapter** makes that site input mode. Any site can opt in, and
  `adapters/tiktok.com.json` ships with it. Sites that work under the daemon keep the fast CDP
  path, unchanged.
- **`session-daemon --input`** launches plain Chrome (the DIVE-5203 login-view flags; it refuses
  `--remote-debugging-*`, `--enable-automation` and `--headless` even from the operator's extra
  args) and drives it through the X display with **`lib/x11.cjs`**. That is a small pure-Node
  X11 client: XTEST pointer, wheel and keys (`isTrusted` in the page; non-ASCII typed through a
  spare keycode, as xdotool does), `GetImage` to PNG, and the window title. No new packages.
- **Same door**: the broker socket, lease, `SO_PEERCRED` attribution and audit log are
  unchanged. Every input step re-checks the lease, a live viewer, and an open handoff.
- **Verbs**: `shot`/`snapshot` return the screen plus the page title. `act` takes pixel steps
  (`click move type press scroll goto wait`). `tree`/`read`/`links`/`run` and selector steps are
  refused by name, with the verb to use instead.
- **The owner's policy** applies to a step's declared `"kind"` (pay/publish/send/delete). A kind
  set to `ask` stops with 73 before anything runs. There is no DOM to read a button's label from,
  so this is declared, not detected, and the docs say so.
- **`handoff <site>`**: agent input is suspended at the daemon, and the owner gets the Connect
  button ("needs you to take over") onto the same window. `viewer` and `serve --login` leave an
  input browser alone, and Connect-Done closes the handoff instead of stopping the browser.
  `handoff --wait` returns when they are done, including when their view ended after they were
  in it.
- **The hard stop stays.** A challenge whose title says so stops an act between steps (75, with
  the handoff command). TikTok's in-page slider does not change the title, so the skill tells the
  agent to hand over the moment it sees one. `status` reads the title and never navigates the
  window.
- A proxied seat is refused input mode (plain Chrome cannot carry a proxy login, DIVE-4951).
- **Input is held until the page takes it, and a lost click fails the step** (quinn, iteration
  1: a CI run sent the harness's click and text, got rc=0, and nothing reached the page).
  Measured on Chrome 153 / Xvfb: input sent within ~100ms of a page's title appearing is
  dropped by Chrome (no mousedown, no keydown), with X focus on Chrome's window all along. It
  is the page coming up, not focus. Forcing focus to PointerRoot or to no window did NOT
  reproduce it. So (1) every input step waits until the title has been quiet 500ms
  (`FIVEDIVE_BROWSER_INPUT_QUIET_MS`, capped at 8s for pages that retitle forever). (2) The
  daemon says `ready` only once Chrome's window is viewable and holds an explicit, confirmed
  keyboard focus. (3) A click checks that the window under the pointer is the browser's before
  the button goes down, and that the browser holds the focus after. Either failure stops the
  plan non-zero instead of returning 0. (4) Keys re-take the focus for the browser, confirmed,
  or fail. `title` now reports `focused` and `quiet_ms`. A step that navigates, then another
  sent before the new page even retitles, can still race. Split such plans, or put a `wait`
  between them.

**Choices, and the alternatives not taken** (main's 15:15Z design note asked for this record):

- *Read through a 5dive Chrome extension* (main's preferred hybrid). Blocked: branded Google
  Chrome ignores `--load-extension` since 137. On Chrome 153 here, both the flag and
  `--disable-features=DisableLoadExtensionCommandLineSwitch` load nothing (measured: no entry in
  the profile's extension settings). The installs left are (a) box-wide enterprise policy
  (`ExtensionInstallForcelist` with a self-hosted CRX). It is root-only, applies to every Chrome
  on the box, shows "managed by your organization", and needs an update server. (b) The owner
  clicks "Load unpacked" once in the viewer, which is a manual step on every box. (c) Editing
  Secure Preferences, which is tamper-protected and is malware's technique. None fits a release
  that must work on every box. The input layer is built so a reader can be added later without
  changing the act side.
- *`chrome.debugger` in an extension*: that is CDP and shows the "being debugged" bar. Not taken,
  per the design note.
- *Chrome's accessibility tree over AT-SPI* (text and element boxes with no CDP and no
  extension): a real candidate for the next step. It needs an accessibility D-Bus and
  `--force-renderer-accessibility` per serve, so it is its own row.
- *xdotool / ImageMagick*: two more packages on every box for about 400 lines of protocol.
  Not taken.
- *Chrome for Testing or Chromium* (they still honour `--load-extension`): a different binary
  than the one the owner signed in with, on the same profile. Not taken.
### Fixed — a login made just before Done is no longer lost (DIVE-5286), 1.24.2

A person signed in to GitHub through the dashboard's Connect, pressed Done 13 seconds later, and was
told to log in again. Every agent then refused the site as logged out. Chrome batches cookie
changes and commits them to disk ~30 s after the first change of a batch, and its SIGTERM shutdown
does not reliably write the pending batch. So a sign-in less than ~30 s before Done was lost
(13 s, 8 s and 9 s on the same box; 20 s ones survived).

- `serve --stop` of a login view now waits for Chrome's next cookie commit before it stops Chrome:
  it watches the Cookies DB for a write after the stop was asked for, and every change made
  before that is in it. The wait is capped at `FIVEDIVE_BROWSER_COOKIE_SETTLE` seconds (default
  24), so the dashboard's Done (revoke, stop and status in one request the proxy cuts at 30 s)
  still answers. What the cap gives up: a sign-in under ~6 s before Done can still be lost.
  Measured through `serve --login`/`--stop` with the real Chrome: a cookie set 8 s before the stop
  was kept 5/5 (stop ~22.5 s), and 0/5 without the wait; set 3 s before, the cap cuts in and it is
  lost (0/3), which is the residual above.
- An agent's plain Chrome is not held: only a login view (`login=1`) waits.
- Then it sends Chrome SIGTERM and waits for it to exit before it stops the display (bounded at
  `FIVEDIVE_BROWSER_STOP_GRACE`, 10 s, then SIGKILL). It returns only once Chrome is gone, so the
  status check Done runs next no longer races the dying browser for the profile. That race was the
  "Failed to create SingletonLock: File exists" that `ls` printed as UNKNOWN.

### Fixed — a signed-in Reddit no longer reads as a security challenge (DIVE-5285), 1.24.1

1.24.0 is DIVE-5200 (an agent stuck on a captcha asks the owner), which shipped in the registry
first (5dive-plugins#140) and reached this repo in 1.30.0 (DIVE-5386). This entry is numbered after
it so both repos name the same fix with the same version.

Every agent reading a connected, signed-in Reddit was told "reddit.com is presenting a security
challenge" and stopped. The reddit adapter probes `/login/`, and that page carries Google's
invisible reCAPTCHA (`<textarea name="g-recaptcha-response">`) whether or not the session is
signed in. The probe checks for a challenge first, and the generic challenge list matches bare
`g-recaptcha`, so a healthy session was read as a challenge. The browser launch and the IP were
not involved.

- `adapters/reddit.com.json` now has its own `challenge_when_dom_matches`: the generic list without
  `g-recaptcha`, plus the words of Reddit's own block pages ("Prove your humanity", "blocked by
  network security"). A signed-in `/login/` reads `authenticated`, a signed-out one `expired`, and
  Reddit's real interstitial is still a challenge.
- The generic default is unchanged. A site with no marker of its own still names a reCAPTCHA page
  a challenge.
- A box that worked around this with a seat copy at `<profile-root>/<seat>/.adapters/reddit.com.json`
  can delete it once 1.24.1 is installed. The seat copy wins over the shipped one until then.

### Fixed — a person signs in through plain Chrome, so Google stops refusing the login (DIVE-5203), 1.23.2

Connect google.com, and every site's "Sign in with Google", was refused whatever the person did:
the view showed the warm serve, which is the session daemon's Playwright launch
(`--remote-debugging-pipe`), and Google refuses a sign-in typed into a browser under automation
control. It was not the box IP: the same refusal on two boxes, and plain Chrome on the same profile
signed in first try.

- `viewer` re-serves a warm browser as plain Chrome (no `--remote-debugging-*`) before it mints.
  Every person's view goes through it: the dashboard's Connect, the Telegram Connect tap and a
  hand-minted link, so no caller has to know the rule.
- New `serve <site> --login` does the same on purpose. `auth` on a display-less box and the Connect
  tap use it, so they do not start a daemon only to stop it again.
- Once nobody is in the view, the next plain `serve` swaps the login browser back for the warm
  session, so a brokered seat is not left behind a browser nobody is using. A box that cannot start
  a daemon keeps the plain one rather than restarting it for nothing.
- A seat with a proxy set keeps the daemon for the login, because plain Chrome cannot carry the
  proxy's login and would sign in from the box's own IP (DIVE-4951). It says so on stderr.

### Fixed — Chrome's temp files no longer pile up in /tmp (DIVE-5190), 1.23.1

A customer box had 3.0G in /tmp that was nothing but Chrome: 256 `.com.google.Chrome.*` files
(~9.7M each) and `scoped_dir*` directories (~52M each). Chrome writes both into `$TMPDIR` and
removes them only on a clean close, and most of this plugin's browsers end with a kill (a timeout,
an evict, a stopped serve), so every one of them left its set behind and nothing swept /tmp.

- Every `5dive browser` launch now gets its own `TMPDIR`, `~/.cache/5dive-browser/tmp/<pid>.<start>`
  (the seat's own home, never /tmp), and every Chrome it starts inherits it: the headless probes,
  the Playwright driver, the session daemon and `auth`'s window.
- It is removed when the command exits, including through a verb's own exit cleanup and after an
  error. A launch that was killed outright is swept by the next launch, which removes every
  directory whose owning process is gone. The process start time is part of the name, so a
  recycled pid does not keep a dead launch's files alive, and a live owner is never touched.
- A served browser (the session daemon, or plain Chrome when there is none) outlives the command
  that started it, so it gets a directory of its own, named for its own pid; it stays while that
  browser runs and is swept by the first command after it stops.
- Where no private directory can be made (no home owned by this user), the launch goes ahead with
  the `TMPDIR` it was given, as before. `FIVEDIVE_BROWSER_TMP_ROOT` moves the root.

`tests/browser_tmpdir_unit.sh` grades it through the real `bin/browser` with a fake Chrome that
litters `$TMPDIR`, and runs in CI.

## Released

### Changed — paying asks by default on a customer box; a third preset, `standard` (DIVE-5148), browser 1.23.0

**Before:** the default was `yolo` — pay, publish, send and delete all ran and were logged
(DIVE-5006, which fixed an owner with no dashboard and no shell being unable to approve anything).
Since then the owner-ask relay turned an ask into one tap in Telegram, so the stop is cheap again.
A page the agent reads can carry hidden instructions; a post or a delete can be undone or
apologised for, and money charged to a customer's card cannot.

**Now:** the default is per kind — `{"pay":"ask","publish":"allow","send":"allow","delete":"allow"}`.
On a box with no policy file, a pay step stops with exit **73** and an ask carrying the payee, the
amount and a screenshot; publish, send and delete run and are logged to `allowed.jsonl` as
`allowed_by: "default"`, and stderr says `ALLOWED (default standard)` (it said `default yolo`).

- **`sudo 5dive browser approvals policy set standard`** is a third preset, this default, beside
  `yolo` (all four allow) and `careful` (all four ask). `set standard` followed by
  `set pay=allow` is `yolo` again.
- **`approvals policy --json`** reports `"mode":"standard"` for exactly this map, then `yolo`,
  `careful` or `custom` as before, so the dashboard switch can show it.
- **Unchanged:** an explicit owner setting still wins over the default; only the owner changes the
  policy (a seat's `set` is still refused, 77); a policy file the granting uid does not own is
  still ignored and the default applies; every allowed step is still logged with its payload and
  its screenshot.
- Our own boxes stay `yolo`: `sudo 5dive browser approvals policy set yolo`.
- Harness: T36b/T36c/T36d and T37 grade the new default, one arm per preset (`standard`, `yolo`,
  `careful`), and T37e's mutant is now the old all-`allow` default — with it, a pay runs.

### Fixed — a plain Enter in a chat composer with no form is a send, and asks under `careful` (DIVE-620), browser 1.22.5

**Before:** under `send=ask`, on Telegram Web, `act` with `fill` on the message composer
(`div.input-message-input[contenteditable=true]`) and then `press Enter` delivered the message:
`step 2 (press) ok`, `verified`, exit 0, and no ask. `stepRisk` read a plain Enter as "submit the
element's form" and looked for that form's submit button. A chat composer is a `contenteditable`
with no `<form>` around it, so the label was `''`, `''` classifies as nothing, and the step ran.
Ctrl/Cmd+Enter was already a send without a label; a plain Enter was not.

**Now:** a plain Enter whose target has no form is `send`, without reading a label, when the
target is a composer: `contenteditable`, `textarea` or `[role=textbox]`. When the target is not a
composer, the focused element is checked the same way. Under `careful` the step stops with exit 73
and a send ask that carries the message's first line. What keeps running with no ask: a plain Enter
in a formless search box (`input[type=search]`, a plain text input), Shift+Enter (a composer's new
line), and a composer inside a form, which still follows that form's submit button.

### Fixed — a `--wait-for` timeout reads as a timeout, and `served` lists the public browser (DIVE-4991), browser 1.22.4

**Before:** a cold `read --wait-for` (nothing served) on a real page said `--wait-for was not
honoured: the served browser for this profile runs a session daemon from before --wait-for
existed … Restart it`, whether the element timed out or arrived. No daemon was in the path. The
executor printed its reply and called `process.exit`, and `read` takes that reply through a pipe,
which carries the first 64 KB and drops the rest. A real page's node list is past 64 KB, so the
JSON arrived cut, no `wait_for` could be read from it, and the only branch for a missing
`wait_for` was the old-daemon one. Restarting changed nothing. Separately, `5dive browser served`
printed nothing while a `_public` browser ran, although `serve _public --stop` found it and
stopped it.

**Now:** the executor waits until its reply has been flushed before it exits, for `tree` and
`snapshot` alike, so the reply arrives whole at any size. A timeout says
`--wait-for=<target> did not appear within <ms> ms` (76). A daemon with no `wait_for` in its reply
is still named as the old daemon, with the restart (76). A cold capture with no verdict says the
`--wait-for` *was not answered*, names the capture, and blames no daemon (76). `served` lists
`_public` while it runs; `ls`, `status` and `probe-all` still skip it, because it is not a login.

### Fixed — a signed-out Telegram Web profile no longer probes `authenticated` (DIVE-4998), browser 1.22.3

**Before:** the `web.telegram.org` adapter's logged-in marker was `class="[^"]*chatlist`. The K
app's signed-out render now carries `class="tabs-tab chatlist-container sidebar …"`, and
`[^"]*chatlist` matches the `chatlist` inside `chatlist-container`. So `status web.telegram.org`
read a signed-out profile as `authenticated` on the first poll, and every acting verb then ran on a
dead session.

**Now:** the marker is `class="([^"]* )?chatlist[ "]`: `chatlist` as a whole class name, at the
start of the attribute or after a space, and followed by a space or the closing quote. On the
2026-09-25 renders it matched 0 on both signed-out renders, the cold render and the curl'd shell, and
1 on the live signed-in render (`class="chatlist virtual-chatlist"`). A signed-out profile whose
page shows neither marker now reads `UNKNOWN`, and the acting verbs refuse it. The README's
shipped-adapter row carries the new marker. The adapter's `_comment` drops its 2026-09-21 "0 on a
logged-out render" note, which no longer holds, and names three fallback markers that measured the
same way: `id=folders-sidebar`, `id=new-menu` and `id=folders-tabs`.

### Fixed — a send's ask lists each recipient once, as the chip's address, browser 1.22.2

**Before:** the ask for a one-recipient Gmail send read `to user@example.comLoading...,
user@example.com`. Recipients were read from every chip and every To/Cc/Bcc field, and a field
with no `email` attribute was read by its text. Gmail's To field is such a field, and its text is
the chip's glued to the hover card's. No address pattern can split `com` from `comLoading`, and the
chip's clean copy was kept beside it, so the owner was asked to approve a send to an address that
does not exist.

**Now:** when the form holds any `[email]` node (a recipient chip), the recipients are those
attributes and the fields' input values only; a field's text is read only on a page with no
`[email]` node at all. The same send asks for `to user@example.com`.

### Fixed — a step that fails fails `act`, whatever `--expect` matched, and the failure names the step (DIVE-4990), browser 1.22.1

**Before:** `act --expect` was graded on the page alone. Measured at 1.13.0 on booking.com: step 2,
`click ref=button/Decline`, failed with "matches nothing on this page", and the run printed
`verified: the page after the steps matches --expect` and exited 0, because the expected text was
on the page before any step ran. `--json` said `"verdict":"verified"` next to a non-zero
`executor_rc`. Without `--expect`, the failure read "a step failed (the executor exited 1)" and did
not say which step.

**Now:** a step that fails fails the run, whatever --expect matched. The order is `step_failed` >
`not_ready` > `not_verified` > `verified`; `verified` needs the executor's exit 0 and the match.
The failure names the step:

```
act: step 2 (click ref=button/Decline) failed: ref=button/Decline matches nothing on this page — the run is NOT verified, whatever --expect matched. Some steps may have run; look at …/page.png before retrying.
```

- `--json` adds `failed_step: {index, op, selector, error}` (null unless the verdict is
  `step_failed`); `selector` is null for a `goto`.
- Both step loops (the cold `driver-playwright` and the warm `session-daemon`) print the failed
  step as one `5dive-step-failed: {…}` line on stderr, from `lib/aria.cjs`.
- `run` is unchanged: its verify is an out-of-band re-read of a different URL, and a red executor
  with a live artifact reads verified there by design — a failure there is what double-posts on a
  retry.

### Added — a redirected landing is said, and a cold run is retried once in the served browser (DIVE-4991), browser 1.22.0

**Before:** a cold `act` or `run` that the site redirected said nothing about it. Measured
2026-09-26 on booking.com: three different search URLs, one copied from a real browser with
`dest_id`, `label` and `ac_meta`, landed on `https://www.booking.com/city/pt/lisbon.html`; the
next `wait_for [data-testid=property-card]` failed with "a step failed (the executor exited 1)",
and nothing said a redirect had happened. A fourth landed on `searchresults.html?nflt=…` with the
dates and `ss` dropped. The same URLs after `serve booking.com` landed on the results (477
properties found).

**Now:** after every `goto` (the `act` URL included) both executors compare the URL asked for with
the one the page is on, and a redirect prints:

```
redirected: https://www.booking.com/searchresults.html?ss=Lisbon&… → https://www.booking.com/city/pt/lisbon.html (path /searchresults.html became /city/pt/lisbon.html); retrying once in the served browser
```

- A redirect is a changed path, or more than half of the requested query keys missing. A moved
  fragment, a trailing slash, or the same path with params only added is not one.
- On the cold executor, while nothing but a `goto` has run, the run stops there and `act` or `run`
  takes the whole step list once through the served browser: served if nothing was, and stopped
  afterwards only if this run started it. That run's result is the verdict. Never twice.
- After a click, fill or any other step, the line alone, and nothing is replayed. The served
  executor prints the line and has nothing to retry in. No session daemon or no Xvfb on the box
  (or `FIVEDIVE_BROWSER_NO_DAEMON=1`): the line alone. A served browser that will not start: the
  run stops at the redirect and says why.
- Optional, where reflex is configured: `5dive reflex landing <site> --state=<file> --json` is
  asked whether the landing answered the request (requested and landed URL, title, at most 300
  characters of visible text — page text leaves the box only under that opt-in). `generic_page`
  or `bot_block` is a redirect, `login_wall` fails with `log in first: 5dive browser auth <site>`,
  `answered` at 0.9 or more overrides a base redirect, and an error leaves the base verdict.
  `FIVEDIVE_BROWSER_REFLEX_TIMEOUT_MS` bounds it (default 60000). With no reflex nothing is asked.
  The 5dive CLI has no `reflex landing` verb yet; until it ships, the call errors and the URLs
  decide, so this tier changes nothing today.
- Harness T41: a changed path retried once in a served browser the run starts and stops (`act`);
  dropped keys retried (`run`); added params, a moved fragment, a trailing slash and exactly half
  the keys not; no replay after a click; reflex's login_wall (cold and warm), answered over and under 0.9,
  generic_page, and an error; no reflex, no served browser, a served browser that will not start; one retry when the served run
  is redirected too; the landing check removed from both loops as the mutant.

### Added — a step whose ref matches nothing is retried once, on the element reflex or a name match picks, browser 1.21.0

**Before:** a step whose `ref=` matched nothing failed with `ref=… matches nothing on this page`,
and the agent had to snapshot, read the refs and send the whole `act` again. Measured on a hotel
site: step 2, `click ref=button/Decline`, failed while the consent banner's button was on the page
under another accessible name. `5dive reflex pick-ref` could already pick a step's element off a
page tree, and nothing in the browser called it.

**Now:** a step whose ref matches nothing is retried once, on the element reflex picks at
confidence 0.9 or more, and the output says so:

```
  step 2: ref=button/Decline matched nothing; reflex picked ref=button/Decline all (conf 0.99); retried: ok
```

- `click`, `fill`, `type`, `select`, `press`, `wait_for` and `upload`, in both executors (a cold
  `act`/`run` and a served browser). pick-ref gets the page's interactive refs, the op (`fill` for
  a `type`), and what the step is for: a new optional step field, `"intent"`, or else the ref's
  role and name (`button named Decline`). A value goes as `{value}`: pick-ref never shows the model
  the value, and a command line is readable by every seat on the box.
- Reflex answering `none`, or under 0.9, is an answer: no retry, and the failure names it
  (`Reflex suggested ref=… at confidence 0.62, under 0.9, so it was not retried.`).
- Without reflex, or when reflex errors: the ONE element of the same role whose accessible name
  equals the ref's ignoring case and outer whitespace, contains it, or is contained in it
  (`name match picked ref=…`). Two such elements, or none, and the step fails exactly as before.
- A step that pays, posts, sends or deletes is never retargeted: read from the ref's own name, the
  picked element's live label and pick-ref's `review_required`. The owner's yes, and the policy
  that lets a kind through, cover the step as written. It fails as before and names the suggestion.
- One retry per step, and only for a `ref=` miss: a CSS selector that matches nothing still times
  out. A first-step miss that is not retried is still "nothing ran" (70).
- Reflex is reached as `propose` reaches it: `_reflex_cli` now looks for the verb's own grant,
  `sudo -n /usr/local/bin/5dive reflex pick-ref`, and uses the plain CLI without it. The standard
  seat sudoers of 5dive 0.54.0 grants no `5dive reflex` verb (not `login-marker` either), so on
  such a seat the root-only key is unreadable and the name match decides; the grant is 5dive's.
- Harness: T40 (reflex's pick retried, cold and warm; the four never retargeted by name, label,
  `review_required` and name match; under 0.9 and `none`; no pick-ref call without reflex; one
  retry; the name match with one, two and no candidates; the retry removed as the mutant).

### Added — a booking.com adapter (a login probe and two dated searches) and google.com's login probe, browser 1.20.0

**Before:** no booking.com adapter shipped, and the shipped google.com adapter had no `probe`.
`status booking.com` and `status google.com` read `UNKNOWN` whether the profile was logged in or
not, so `run` refused on both — `run google.com send` included, until someone wrote a probe into
the seat's `.adapters/` — and a dated hotel search meant writing an adapter by hand.

**Now:** `status booking.com` and `status google.com` read `session expired — human action
required` (exit 75) on a logged-out profile and `authenticated` on a logged-in one, so `run
google.com send` works on a logged-in box with nothing written by hand. booking.com also ships two
actions that search by date:

```bash
5dive browser serve booking.com
5dive browser run booking.com hotels --city=Lisbon --checkin=2026-10-14 --checkout=2026-10-15 \
                                     --adults=2 --rooms=1 --max_eur=120
# -> step 1 (goto) ok / step 2 (wait_for) ok, then NOT VERIFIED (exit 1, see below);
#    the result page lists the hotels, cheapest first
```

- `search`: every property type under `--max_eur` per stay, cheapest first. `hotels`: the same,
  hotels only (`ht_id=204`) rated 8+ (`review_score=80`). Both take `--city --checkin --checkout
  --adults --rooms --max_eur`, dates YYYY-MM-DD; `--city` is the name as a person types it, no
  dest_id needed.
- Run `5dive browser serve booking.com` first. A cold `act` or `run` of any results URL, even one
  copied from a real browser, is redirected to an undated city page; the same URL through the
  served browser returns the dated results. Measured 2026-09-26: `ss=Lisbon` alone, 477 properties
  found; `hotels` for Lisbon 14–15 Oct, 2 adults, at most 120: 25 hotels, the cheapest EUR 95.
- Expect NOT VERIFIED. The verify is a public fetch of the results URL, and Booking answers a
  public fetch with a different page, so it cannot re-read the results. Read the result page.
- Both probes were measured on both halves, and both markers are regexes (`grep -iE` cold,
  `RegExp` in the served browser):
  - booking.com probes `/` for `data-testid=["']?auth-link-in-view`: 1 match in each of two
    logged-out renders, 0 logged in. Not the Sign in link's href,
    `account.booking.com/auth/oauth2?client_id=`: as a regex `2?` is an optional 2, it matched 0
    logged-out renders, and every logged-out profile would have read `authenticated`.
  - google.com probes `https://accounts.google.com/signin/v2/identifier` for its title,
    `<title>Sign in - Google Accounts</title>`: 1 match logged out, 0 logged in. Not
    `myaccount.google.com`: logged out, that is a marketing page with 0 matches.
- A seat file of the same name in `.adapters/` still wins over the shipped one.
- Harness: T39 (both files, both markers as regexes against both halves, `status` through the real
  probe, the tree before this change as the mutant); T35g now runs the shipped google.com file on a
  logged-out profile.

### Added — a `type` step: key by key, for search boxes and autocompletes that open on keystrokes, browser 1.19.0

**Before:** `act` and `run` could only `fill` a text box, and `fill` puts the value in with one
input event and no key presses. A search box whose suggestion list opens on typed keys never
opened. Measured on a live hotel search with nothing connected, at 1.18.0: `fill` "Lisbon" and
then Search went to the results for an empty city ("0 properties found"); `fill` "Lisbo",
`press` "n" and a `wait_for` the suggestion timed out after 30 s.

**Now:** a `type` step clears the field, as `fill` does, and types the value one key at a time,
so the suggestion list opens and a `wait_for` and a `click` pick from it:

```bash
5dive browser act <url> --steps='[{"op":"type","selector":"ref=textbox/Where to?","value":"Lisbon"},
                                  {"op":"wait_for","selector":"text=Lisbon, Portugal"}]'
```

- Use `type` for search boxes and autocompletes that react to keystrokes, and `fill` for plain
  inputs.
- `{"op":"type","selector":…,"value":…}` takes an optional **`delay_ms`** between keys: whole
  milliseconds, default 50, at most 1000. Anything else is refused before the browser opens
  (69: nothing ran).
- `act` and adapter steps both take it: the vocabularies are now
  `goto fill type click wait_for select press` and, for an adapter,
  `goto fill type click wait_for select upload press`. Its value takes `{key}` arguments exactly
  as `fill` does, and a missing one is refused the same way.
- It is not one of the owner's four: typing runs without asking, under `careful` too. The click
  that sends is still the step that asks.
- A line break in a `type` value is refused before the browser opens (69: nothing ran), from a
  `{key}` argument too: typed, it is the Enter key, which sends the form without the owner's
  policy reading it. Press Enter as its own step.
- The step's bound is the step timeout plus the typing time, so a long value is not cut off
  half-typed.
- Both step loops (`driver-playwright`, `session-daemon`) run it through one function in
  `lib/aria.cjs` (`typeKeys`, `locator.pressSequentially`).
- Harness: T38 (a stub search box whose suggestions open only on keydown: `type` opens it and
  `fill` does not, cold and warm; `type` in `act`, on a ref, and in an adapter step; `{key}`;
  `delay_ms`; not one of the owner's four; a line break refused, cold and warm; a mutant that
  maps `type` to `page.fill` in both executors and goes red).

### Changed — approvals default to yolo: pay, publish, send and delete run and are logged; presets `yolo`/`careful`, a `mode` field (DIVE-5006), browser 1.18.0

**Before:** every pay, publish, send and delete step stopped in front of the button with exit 73
until the owner said yes. Measured on a box at 1.17.0: an owner with no dashboard and no shell
could not approve, could not relax the policy, and every send stopped dead.

**Now:** on a box with no policy file, all four run. Each step is still written down in the seat's
`allowed.jsonl` with its payload and the act's screenshot, as `allowed_by: "default"`, and the
agent's stderr says `ALLOWED (default yolo): <kind>, step N, …`. `run google.com send` sends and is
verified in Sent without an approval id.

- **`sudo 5dive browser approvals policy set careful`** puts the stop back for all four (exit 73,
  the ask, the owner's `approve`, exactly as before). **`set yolo`** makes all four allow again.
  **`set <kind>=ask|allow`** still changes one kind, on top of either preset.
- **`5dive browser approvals policy --json`** (and `FIVEDIVE_JSON_MODE=1`) adds `"mode"`: `yolo`
  (all four allow), `careful` (all four ask) or `custom`, computed from the four, never stored. The
  text form prints a `mode` line.
- Only the owner changes it: a seat's `set yolo`, `set careful` or `set <kind>=…` is refused (77)
  and writes nothing. A policy file the granting uid does not own is ignored and the default
  applies, so a seat can neither loosen nor tighten it. A kind the file leaves out, or gives any
  value other than `ask` or `allow`, is the default too.
- A policy file written by 1.17.0 keeps what it says: an owner who ran `set send=allow` there has a
  file with the other three at `ask`, and keeps them until they `set yolo`.
- A preset or `<kind>=…` without `set` is now a usage error (64) rather than a silent read.
- The step loops (`driver-playwright`, `session-daemon`) are unchanged: both already run whatever
  `allow_kinds` the front door sends, and the front door now sends all four by default.
- Harness: T37 (no-file default for `act` cold and warm and for `run google.com send`, `careful`,
  `mode`, the seat refusals, and a mutant that restores the `ask` default); the arms that grade
  the stop (T32e, T32h, T35, T36) now run under `careful`.

### Added — reflex drafts a login check, the owner approves it, drift flags one that decayed (DIVE-4997), browser 1.17.0

A site with no adapter cannot probe `authenticated`, so every page verb refused it until someone wrote
a marker by hand. DIVE-4931 measured `5dive reflex login-marker` on a real box and let it out of
shadow on three conditions: a signed-in render so both halves are verified, the owner sees every
candidate and not only the pick (confidence was 0.20 to 0.61), and challenge and no-candidate
refusals stay refusals. This release is those conditions, built into the browser for every agent.

- **`5dive browser propose <site> [--url=] [--spa]`** (the login's owner; a brokered seat is
  refused). It runs `capture`, refuses a challenge page on EITHER half and a profile that is not
  logged in (both renders the same page), then asks `5dive reflex login-marker --json`, retrying with
  `--spa` when the signed-out half has no candidates. The proposal and its renders are stored PENDING
  in the seat's `.adapters-pending/` (0700). Nothing reads adapters from there. A proposal with no
  candidate is never stored.
- **The probe starts one on its own.** When a login has no adapter (the status the dashboard reads
  after Connect, or a page verb's gate), a background `propose` runs (inline under `probe-all`, whose
  systemd unit would kill a background child when it exits), at most once per
  `FIVEDIVE_BROWSER_PROPOSE_RETRY_S` (6 hours) per site, never again for a site the owner rejected,
  and only when `reflex status --json` says `configured:true`. The status line then says a login
  check is waiting. `FIVEDIVE_BROWSER_AUTO_PROPOSE=0` turns it off.
- **`sudo 5dive browser adapters pending [--json]`** shows reflex's pick AND every candidate, with its
  counts on each half. **`adapters approve <site> [--marker=mN] [--signed-in=mN]`** takes the pick or
  any other candidate. It is refused with no signed-in render, or on a challenge render. It re-counts
  the chosen marker on the stored renders with the probe's own `grep -iE`, and never trusts the counts
  the file claims. Then it writes the seat's `.adapters/<site>.json`, AS the seat and never over an
  existing file. It never writes the package's `adapters/`. The `_comment` and `_reflex` record that
  reflex proposed it, who approved it, when, and the counts. The renders are deleted. **`adapters
  reject <site>`** deletes the proposal. Approve and reject are the box owner's: root, and not an
  agent seat's sudo (DIVE-4982's rule).
- **`5dive browser adapters drift [<site>] [--json]`** re-captures each of this seat's logins that
  has an adapter. It flags DRIFTED any marker that stopped classifying both halves, which is the
  case of the shipped Telegram marker that matched the static shell (DIVE-4931/4998). It writes
  `<seat>/.5dive-drift.json` and exits 1 on a drift. `probe-all` runs it at most once per
  `FIVEDIVE_BROWSER_DRIFT_EVERY_S` (a day) and prints a drift, never failing the timer for it.
  `FIVEDIVE_BROWSER_DRIFT_ON_PROBE=0` turns that off.
- Harness: `tests/browser_reflex_propose_unit.sh`, a new CI step.

### Added — the agent asks, the owner taps Connect in Telegram, no dashboard (DIVE-4992), browser 1.16.0

An agent that needed the owner logged into a site had nothing it could send. The viewer link needs a
bind that only the dashboard's session could register, so the agent walked the owner through
Connected sites by hand. lodar's Booking.com run on 2026-09-25 hit exactly that.

- **`5dive browser connect-request <site> --reason=<why>`**: the agent's verb. It hands the request
  to root, which mints a one-time code, keeps only its sha256, and sends the seat's paired owner a
  Telegram message with a **Connect <site>** button carrying the code. The seat never holds the code
  before the tap. A request binds nothing.
- **`_connect` (root, `sudo -n 5dive browser _connect`, parameters NUL-separated on stdin)**: `tap`
  re-checks the code, that the tap came through the seat whose bot carried it, and that the tapper
  is that seat's paired owner. Then it does what the dashboard's Connect does, on the box: serve
  (auth first when there is no profile), a viewer with a fresh 128-bit bind, and the bind registered
  with shelld over loopback with the connectord token. It prints the one-time URL for the Telegram
  plugin to send as code, plus a Done code. `done` revokes the view, stops the browser, and probes.
  A refused tap (wrong person, wrong seat, made-up code) does not burn the owner's button. Every
  code is one-shot.
- The control plane is not involved, so zero standing access (DIVE-462) is untouched. The
  automation token is not used.
- **Limits of this release:** only Claude Code's Telegram bridge relays the tap. Any other runtime
  is refused up front instead of getting a dead button. A standard-tier seat has no grant for
  `_connect` yet and is told to use the dashboard. A root-all seat could do all of this without the
  owner, as it always could.

### Added — the approval ask shows the payload, the owner sets a policy per kind, and a seat cannot approve itself (DIVE-4982), browser 1.15.0

- **Before:** a Gmail send stopped with 73 and the ask read `"Send (Ctrl-Enter) Send". OK?`. That
  is the button, with U+202A/U+202C bidi marks round the shortcut, with no recipient, subject or text. The only way to say yes
  was `sudo 5dive browser approve <id>`, which an owner on Telegram cannot run. An agent seat ran it
  on its own ask and was granted (`approved_by: agent-…`), because a seat's `sudo 5dive` is root.
- **After:** the ask reads `I am about to send a message on <site>: to ann@…, bob@… · subject "Q3
  numbers" · "Hi both, figures attached". OK?`. When the 5dive CLI has `owner-ask`, the ask is
  handed to it and reaches the owner with Approve and Decline. A seat's `sudo … approve` is refused
  without the owner's proof. The owner can set `send=allow` once, and sends then run and are logged.

What changed, and the knobs:

- **`payload`** in the request (`send`: `to`, `subject`, `first_line`; `pay`: `payee`, `amount`;
  `publish`: `text`, 280 characters; `delete`: `item`), read from the live page before the step by
  `lib/aria.cjs` `stepRisk`, shared by both step loops, for `act` and a guarded `run` alike. Bidi (U+200E/F, U+202A–202E, U+2066–2069)
  and C0/C1 characters are stripped from it and from `label`. `approvals` and `approve` print it.
  An empty payload is said to be empty, never replaced by the label.
- **`approvals policy [--json]`** → `{"pay":"ask","publish":"ask","send":"ask","delete":"ask"}`. It
  is JSON on `--json` and on `FIVEDIVE_JSON_MODE=1`. **`sudo 5dive browser approvals policy set
  <kind>=ask|allow`** is the owner's only: a seat uid, or `sudo` by an `agent-*` user, is refused.
  The store is `<profile root>/.approval-policy.json`, root `0644` (override:
  `FIVEDIVE_BROWSER_APPROVAL_POLICY`), and a file the granting uid does not own is ignored. With
  `allow`, the step runs and one line goes to `allowed.jsonl` in the seat's approvals directory,
  with the payload and the act's `page.png`. A guarded `run` (`run google.com send`) reads the same
  policy.
- **`approve <id> [--deny] --human-proof=<nonce>`**: from `sudo` by an `agent-*` user, `approve`
  and `--deny` need a nonce whose sha256 is the request's `nonce_hash`, trusted only in a request
  the granting uid owns. A root login, sudo from the owner's account and the dashboard are unchanged.
- **`5dive owner-ask browser <request-file>`** is run, fail-soft, after the ask is written
  (`FIVEDIVE_BROWSER_CLI` names the CLI). A CLI without the verb leaves the ask as it was.

### Added — `run google.com send`: a Gmail message in one command, the owner's yes, read back in Sent (DIVE-4984), browser 1.14.0

- **Before:** there was no google.com adapter, so a mail meant an `act` with steps the agent wrote
  itself. And an adapter could not have verified one: `run` re-read `verify.url` with a cookieless
  `curl`, so `https://mail.google.com/mail/u/0/#sent` came back as the sign-in page and every Gmail
  send ended NOT VERIFIED (rc 1), sent or not. A subject with `&`, `#` or a space broke the compose
  URL, because `{key}` values were spliced into URLs raw.
- **After:** `5dive browser run google.com send --to=<addr> --subject=<s> --body=<b>` opens compose
  with To and Subject filled, types the body, and stops in front of Send with exit 73 and an
  approval id. The owner's `sudo 5dive browser approve <id>` now shows the `--to`, `--subject` and
  `--body` it is saying yes to. The same command with `--approved-id=<id>` sends, waits for Gmail's
  "Message sent", and re-reads the Sent folder in the same profile:
  `verified: send is live at https://mail.google.com/mail/u/0/#sent (re-read in this profile)`.

What changed, and the knobs:

- **`verify.in_session: true`** (adapter): the re-read goes through the executor that acted (the
  warm session, or the cold driver), in the same profile, under the same lease. It is a fresh load
  of `verify.url`, graded with `--expect`'s window (`FIVEDIVE_BROWSER_EXPECT_WAIT_MS`, 5000).
  **`verify.wait_for`** waits for the page first. **`verify.scope`** grades only the first element
  that matches, so for Gmail an older mail with the same subject further down Sent cannot pass. Either
  one without `in_session` is refused at load. Without `in_session`, the verify is the curl it was.
- **`"guard": true`** (adapter action): pay/publish/send/delete stop a `run` the way they stop an
  `act` (exit 73). **`--approved-id=<id>`** spends the owner's yes, which is bound to that action
  with those arguments, once, for 30 minutes. An action without `guard` behaves as before.
- **Arguments are encoded for where they go**: into a step's or the verify's `url`, URL-encoded (both
  step loops); into `verify.expect`, regex-escaped, so "Q3 (draft)" matches itself. `fill` values
  are typed as given.
- **Not shipped: the login check.** google.com's signed-out page was not measured, so the adapter has
  no `probe`. Until one is added, `status google.com` reads UNKNOWN and `run google.com send` refuses
  with 75 before a step. Measure it with `5dive browser capture google.com`, draft the marker with
  `5dive reflex login-marker`, and put the `probe` in the seat's `.adapters/google.com.json`.

### Added — the browser waits for the page, names a loading screen, and never hangs a read (DIVE-4983), browser 1.13.0

On a live web app the page an agent got was not the page it asked for. Measured on a Gmail inbox:

- **Before:** `snapshot <inbox> --interactive` printed `4 addressable node(s)` and exited 0. The four
  were the loading splash's help links and "Try reloading the page", and nothing said so. `read`
  never came back (killed by `timeout 200`, nothing written). `act … --expect='Message sent'` ran
  every step and printed NOT VERIFIED, while its own `page.png` showed the toast and the mail was
  in Sent. No single command gave the refs of a loaded inbox.
- **After:** `snapshot <inbox> --interactive --wait-for='[role=main]'` captures once the inbox is on
  screen and lists `button/Compose`. Without `--wait-for` the splash is named: `LOADING SCREEN` on
  stderr, `loading_screen: gmail` and `partial: true` in `page.meta.json` and `page.md`, exit
  **76**. `read` comes back within a wall-clock cap with what had loaded, marked `partial: true`.
  `act --expect` re-reads the page until the toast shows, and passes.

What changed, and the knobs:

- **`--wait-for=<target>` on `snapshot`, `read` and `act`**: a CSS selector, `ref=<role>/<name>`, or
  `text=<words>`, bounded by `FIVEDIVE_BROWSER_STEP_TIMEOUT` (30 s). One that never appears is exit
  76 with the capture shipped as `partial: true`. `read --wait-for` renders through the executor or
  the warm session (`capture: playwright` / `session-daemon`). Both step loops (the cold driver and
  the session daemon) wait through one function in `lib/aria.cjs`.
- **Known loading screens**: one table, `LOADING_SCREENS` in `bin/browser`, one line per screen
  (name, host, a sentence, a ceiling on interactive nodes). Gmail's splash is the first row.
  **Exit 76** is new: the page was not ready. It is not 75, so do not log in again, and do not re-run
  an act's steps.
- **`read`'s wall clock**: `FIVEDIVE_BROWSER_READ_CAP_MS` (default 30000). Chrome gets `--timeout`
  at the cap and dumps what loaded (`partial: true`). A Chrome that ignores it is killed a few
  seconds later, and `read` exits 76 rather than hanging.
- **`--expect`'s window**: `--expect-wait=<ms>` / `FIVEDIVE_BROWSER_EXPECT_WAIT_MS` (default 5000).
  It is matched against the document and the visible text, toasts and `aria-live` regions included,
  and the read that matched is the one that ships. `--expect-wait=0` is the old single read.
- **`act` leaves the snapshot triple**: `tree.json` (`--interactive` narrows it), `page.md` and
  `page.meta.json`, beside `page.html`, `page.png` and `after.json`.
- A browser served before this release runs the old session daemon, which ignores `--wait-for`.
  That is reported as not honoured (76), never as met. Restart the serve to pick up the new daemon.

### Added — a box's browser can go out through the customer's own proxy (DIVE-4951), browser 1.12.0

Some sites refuse a datacenter IP ("Request blocked by network security"), and a box is one.
Until now there was nowhere to plug a fix in: neither Playwright launch passed a proxy, and
Chrome's `--proxy-server` cannot carry the username and password every paid proxy uses.

- **`proxy set <scheme://user:pass@host:port>` / `proxy show` / `proxy clear`.** Per seat, one
  line, 0600, in the seat's own 0700 profile root. `show` masks the password; the value is in no
  log line, no refusal and no `status`. `proxy set -` reads it from stdin. SOCKS with a login is
  refused up front (Chrome under Playwright cannot authenticate to SOCKS).
- **Both launches use it** — the session daemon and the cold driver pass Playwright's
  `proxy: {server, username, password}` through one shared parser (`lib/proxy.cjs`). With
  nothing set there is no `proxy` key, so the launch is byte-for-byte what it was. A setting that
  is there and cannot be read or parsed refuses the launch rather than going out direct.
- **A running served browser is not restarted.** `set`/`clear` name the served browsers still on
  the old route and the command that moves one; a seat that is not the box seat is told that box
  logins follow the box seat's setting.
- **Still direct:** plain-Chrome launches (the scheduled login check on an unserved site, a cold
  `read`/`shot`/`capture`, `auth` with a display). README "Limits: sites that block datacenter
  IPs" says so.

### Added — the browser acts, on any website, with nothing connected (DIVE-4943), browser 1.11.0

lodar, 2026-09-24: *"all examples are read only — i want our browser show that agents can act"*
and *"can our agent just use browser even if Connected sites: 0?"*. Before this, no agent could
click or type anywhere (every shipped adapter had `actions: {}`), a box with zero connected
sites could not use the browser at all, and 10 of the 13 sites the dashboard offers connected but
could not be read.

- **`act <url> --steps=<json>`.** Click, fill, select and press on refs from `snapshot
  --interactive`, in one tab under one lease, through the same executors and step vocabulary as
  `run`. `--expect=<regex>` grades the page as the steps left it (re-read without reloading);
  `page.png`, `page.html` and `after.json` land in the artifact directory. With a served browser
  and no URL, `act` continues on the page it is holding. `upload` is not an act step.
- **A URL in place of `<site>`, and a public profile.** Every page verb (`read links shot snapshot
  tree act`) takes a URL and picks the profile: the host's one login, or `_public` (a per-seat
  profile with nothing logged in and no login probe) when there is none. `ls`, `served`,
  `status` and `probe-all` never list `_public`, so the dashboard's Connected sites stays logins.
- **A generic sign-in check for sites with no adapter.** A page verb's gate no longer refuses every
  no-adapter site as UNKNOWN. It refuses a page that is visibly a sign-in (a password field, a form
  posting to a login/session/auth path, a sign-in URL after redirects) or a challenge, and
  otherwise proceeds, saying every time that no adapter confirmed the login. `status` still says
  UNKNOWN for those sites; only the gate in front of a render reads the generic check.
- **Several accounts per site.** A profile is `<site>_<label>` (`github.com_work`). The adapter,
  probe URL and host scope key on the site; the lease and directory on the whole name. A URL
  with two logins for its host is refused, naming both, never guessed.
- **Paying, posting, sending and deleting wait for the owner.** The executor reads the live
  element's label before each click and each Enter (Ctrl/Cmd+Enter is always a send) and stops
  in front of one, exit 73, with the ask, a screenshot and an approval id. `sudo 5dive browser
  approve <id>` (root, i.e. the owner's surfaces) grants exactly those steps, once, for 30
  minutes; `--approved=<id>` spends it. Enforced in both step loops (the one-shot driver and the
  session daemon) from one shared function in `lib/aria.cjs`. It catches the literal buttons; a
  purchase behind a button labelled "Continue" is not caught, and the docs say so.
- **A `use-browser` skill that sends agents to the browser.** It fires on web tasks ("go to
  <site> and …", buy/book/fill/submit, anything a normal fetch cannot do) and teaches snapshot →
  act by ref → verify, plus the owner-approval stop. `connect-site` no longer tells agents to use a
  normal fetch for public pages; it points them at `use-browser`.

Tests: T32a–h (zero-site act and read, generic check, two accounts, the owner's four in both
executors), each with its mutant: no URL route → the zero-site box cannot act; no generic check →
the live no-adapter login is refused again; the executor's guard removed → the order is placed.
T2c7/8 and T15b were changed on purpose: `approve` joins root's verbs, and a no-adapter page with
no sign-in form now renders.

### Fixed — Connect opens the site, not a blank page, and the viewer's browser runs sandboxed (DIVE-4944), browser 1.10.6

lodar on old-clay, 2026-09-24: *"opens about:blank instead of website and also warning 'You are
using an unsupported command-line flag: --no-sandbox'"*. Both came from the warm session
(DIVE-4621, 2026-09-20), and both reached every site on every box.

- **The site opens.** The cold `serve` launched Chrome at the site's URL. The session daemon that
  replaced it launched Playwright's persistent context with no URL, so the first tab was
  `about:blank`. `serve` now hands the daemon that URL (`FIVEDIVE_BROWSER_START_URL`, the same
  `_site_url` as before). The daemon loads it without holding `ready` and only for http(s). A
  failure is noted in the daemon log and the session stays up.
- **The sandbox is on.** The daemon passed `--no-sandbox`, and Playwright added a second one. That
  put the warning bar on every viewer and ran the logged-in browser a person looks at without
  Chrome's renderer sandbox. It now launches sandboxed, except as root (where Chrome refuses) or
  with `FIVEDIVE_BROWSER_NO_SANDBOX=1`. If a sandboxed launch fails, it retries once without the
  sandbox and says why, rather than losing the session. The cold path never passed the flag, so
  this matches what `serve` ran before 09-20.
- **Not changed:** the headless probe, shot and read launches and `driver-playwright` still pass
  `--no-sandbox`. They show no bar; they are tracked with the any-site work (DIVE-4943).

Tests: T31a–d (start URL loaded, sandbox on for non-root, one-retry fallback, a `file://` start
URL refused). T25c now reads the step order from the run's own records.

### Added — `browser capture <site>`: both halves of a login check, on disk, in one command (DIVE-4929), browser 1.10.5

`5dive browser capture <site> [--url=<probe url>] [--out=<dir>]` saves the probe page twice signed
out (two throwaway profiles, the probe's own command) and once signed in (this login's profile, or
the served session through the daemon). The files are 0600 and go in a 0700 directory. The command
prints the `sudo 5dive reflex login-marker …` line that drafts the site's login check from them
(5dive CLI, DIVE-4928, shadow).

- **Owner only.** A brokered seat is refused with 77, because the signed-in render is the
  account's page, for a site no probe has cleared for reading.
- **It never overwrites a directory.**
- **It warns when both halves show the same page title.** That usually means the profile is not
  logged in. A byte comparison misses this, because sign-in pages carry per-render tokens.
- **It classifies nothing and writes no adapter.**

Tests: T30a–g, including a mutant (the broker refusal dropped → a brokered seat gets the file).
Released as 1.10.5 so a box can pull it: the both-halves measurement (DIVE-4931) runs on a box,
and a verb without a version of its own reaches none. The box converger's floor stays at 1.10.4,
because nothing a box needs depends on this verb. A box that runs the measurement upgrades by hand. On a box keyed to the
`browser@5dive-plugins` registry copy, that needs the registry mirror at 1.10.5 first.

### Fixed — a hired agent can use the box's logins: its lease is really held, and it waits out a status check instead of being refused (DIVE-4927), browser 1.10.4

Marcus on exact-swallow, 2026-09-24: a second seat's brokered `read` and `run` against the box's
github.com login were refused with *"whoever sent this did not hold [the lease]"*, while `lease
--status` read **free**. There were two defects.

**The brokered lease was dead on arrival.** A brokered seat cannot write inside the owner's 0700
profile, so the daemon spawns `_broker-lease` as the owner to take the lease for it. That child
became the lease's anchor pid, and it exits as soon as it prints the token. Even with a live anchor,
the owner's `kill -0` on another seat's process is EPERM, which read as "no such process". The
caller now sends its own pid as `anchor`, and the daemon accepts it only if `/proc` says it belongs
to the SO_PEERCRED uid (a foreign pid gets exit 77 and nothing is written). Holder liveness now reads
`/proc` instead of trusting `kill -0`.

**The daemon refused any request that overlapped another.** `status` probes run through the daemon
without a lease by design, so a leased caller that landed inside one was refused and blamed for it.
A request now waits a bounded time (`FIVEDIVE_BROWSER_BUSY_WAIT_MS`, default 60s). Past that, the
refusal names the op in flight, its seat and its age. Acting ops still re-read the lease before
every step.

**Reaching a box:** a site whose daemon is already running keeps the old code until that site's
`serve` restarts.

### Fixed — an admin agent can start the box login's browser itself, instead of handing a human a shell command (DIVE-4813), browser 1.10.3

lodar, on wavy-mesa 2026-09-22: an admin-tier agent asked to open Telegram Web — a site **this box
had already connected**, under the `claude` seat — and answered *"Blocked … as agent-claude-yak I'm
refused even through `sudo 5dive`"*, then printed `sudo -u claude 5dive browser serve
web.telegram.org` for a person to run. The site login is per BOX by design (DIVE-4662); the agent
could not reach it.

**The door that shut was not the 0700 profile and not the plugin's caller guard.** It was the
DIVE-4348 root-drop. A brokered seat can only act through a *running* daemon, and starting one is
the owner's act, so the agent's only lever was root via the admin sudoers class
(`/usr/local/bin/5dive *`). The drop spent that lever: on `sudo 5dive browser serve` it re-executed
unconditionally as `SUDO_USER` — the seat that cannot read the profile — and landed back in the same
refusal. The advice it printed then asked for `sudo -u claude`, a **runas the admin grant does not
contain**; 5dive-cli says so in `write_admin_sudoers`: *"neither an admin nor a standard agent can
`sudo -u claude`"*. So the one command offered was one no agent on the box could run.

Root now becomes the seat that **owns** the session for that one verb. `_root_drop_target` picks
`$BOX_SEAT` when, and only when, the caller owns no store for the site *and* the box has published
an `.offered` marker for it — both box state, never caller input; the target is a constant, so a
site named `root` steers nothing. The caller still never opens the profile directory: the daemon
runs as the owner and the caller acts over the socket exactly as before.

**No new grant and no new sudoers class.** Reaching euid 0 here already required the admin class,
which a standard agent's scoped drop-in does not contain — so **euid 0 is the tier check**, and
standard tier is unchanged: it does not read box-level sites, because an identity is never a grant.
`--stop` stays the owner's, for the reason `lease --release` already refuses a brokered caller —
tearing down a browser several seats and a human viewer share is not done on another seat's behalf.
The on-behalf drop also scrubs `FIVEDIVE_BROWSER_SEAT` (which would re-point the store this exists
to open) and sets `FIVEDIVE_BROWSER_ON_BEHALF_OF` itself, so the audit row naming who asked cannot
be forged by the caller.

Both refusals now name a verb the agent can run **from its own seat** — `sudo 5dive browser serve
<site>` — instead of one only a human could execute.

The decision is a function taking the calling seat as an argument, reached by a hidden read-only
`_drop-target` verb, because the drop itself is gated on `$EUID` and `$EUID` cannot be faked: an arm
written against the inline block would grade the real thing only where the runner happens to be
root, green-by-blankness elsewhere, with nothing in the output to tell the two apart.

### Added — `served` and `forget`: a running browser you can stop, and a site you can log the box out of (DIVE-4791, ported by DIVE-4797), browser 1.10.2

**This code landed in the frozen registry copy first** — `5dive-plugins@023a95cb`, browser 1.10.0,
merged 2026-09-21 — because that is the tree DIVE-4791 was built against. It reaches nobody there:
`_bs_plugin_add` tries THIS repo first, and the converger's floor is a `min()` over both copies, so
a capability released into one of them rolls out to zero boxes
(`community/wiki/a-forked-plugin-makes-the-converger-floor-a-min-over-both-copies.md`). The port is
the rollout.

**The version is 1.10.2, not 1.10.0.** This repo's `main` was already at 1.10.1 (DIVE-4794, the
probe wait) when the port was cut, and `plugin upgrade` compares the version number only — a second
1.10.0 with different bytes is never fetched, and 1.10.1 is a version the fleet can reach that does
NOT carry these verbs. Anything that gates on the capability must therefore ask for **1.10.2**, not
for the number written on the frozen copy.

`served` prints the seat's running browsers, one site per line and nothing else. It is a separate
verb rather than a column in `ls` because the dashboard PARSES `ls`'s `"<site>  <iso> <state>"`
line: a marker appended there would have made every served site read as never-probed on the API
already deployed. A box whose plugin predates the verb exits non-zero, which the dashboard reads as
"nothing is served" and offers no Stop control — fail closed.

`forget <site>` is the way out, and it is the delete: a profile IS the login, so stopping the
browser (`serve --stop`, `evict`) deliberately keeps it. It revokes the viewer, stops the browser
through the graceful daemon shutdown, withdraws the box offer, audits into the SEAT store — not
into the directory it is about to remove — and deletes the profile. It refuses while a person is in
the viewer or a caller holds the lease, which are evict's two refusals for evict's reason, except
that here the loss is unrecoverable.

### Fixed — a probe that read the static shell could not classify a single-page app, and a brokered `snapshot` could not write (DIVE-4794), browser 1.10.1

lodar connected Telegram Web on his box, the broker worked — the agent seat drove the
`claude`-held session through the rendezvous socket, audit rows and all — and the agent still
could not do anything with it, because **classifying** the session failed and every acting verb
is gated on `authenticated`.

**The page had not decided yet.** `https://web.telegram.org/k/` ships one static index for both
login states (`<body class="… has-auth-pages …">` in the bytes the server sends) and removes that
class in JavaScript once its own network init decides it is logged in. The probe dumped the DOM at
domcontentloaded plus a fixed 800 ms, which is before the decision — so at probe timing a LIVE
session and a DEAD one were identical in every field a marker could read (measured 2026-09-21: the
same profile that `snapshot` showed with `auth-pages` 0 and `chatlist` 9 when settled still carried
`auth-pages` under the probe). An adapter written against the shell therefore stamped `expired` on
a live login at 16:58Z and `snapshot`/`read` then refused "logged out"; the other marker choice —
the sign-in page's CONTENT — cannot false-alarm but reads `authenticated` on a cold expired
profile, which is fail-OPEN.

Two changes, and they only work as a pair:

- **`probe.logged_in_when_dom_matches`** — an adapter may name what a LOGGED-IN page looks like.
  `authenticated` stops being an inference from the logged-out marker's absence and becomes a
  match.
- **the probe WAITS** — where a positive marker exists, the warm (daemon) probe polls the live
  page and the cold probe looks again, up to `FIVEDIVE_BROWSER_PROBE_WAIT_MS` (default 8000),
  returning the instant either marker appears. A page that shows NEITHER inside the budget is
  `UNKNOWN`, never `authenticated` by elimination — `run` and `shot` stay refused, which is the
  fail-closed half.

An adapter with no positive marker is byte-for-byte unchanged: one look, classified on the
negative alone. The wait exists only where there is something to terminate it, so `github.com`,
`x.com` and `reddit.com` pay nothing for it. The daemon never classifies — the markers ride in the
request only so it knows when to stop waiting, and the verdict is still `bin/browser`'s grep, so
two regex engines can never disagree about a login.

**Ships `adapters/web.telegram.org.json`.** The positive marker is measured on both halves
(`class="…chatlist` — 9 on the settled live session, 0 on the shell and on a logged-out render).
The logged-out marker is half-measured and the file says so: it matched 0 on the live session, but
the K app never painted its sign-in page inside the probe's window on a fresh profile, so "it
matches a logged-out page" is unverified. That gap fails SAFE only because of the change above —
neither marker matching is `UNKNOWN`, which asks a person, not a login, which would lie.

**A brokered `snapshot` could not write its evidence.** `snapshot` staged artifacts in a directory
0700 to the CALLER and named that path in the request; the daemon runs as the profile's OWNER, so
it died with `EACCES: permission denied, open '/tmp/5dive-browser-read.XXXX/page.html'` — the verb
the skill tells an agent to reach for first, dark for every seat that does not own the login.
A brokered request now asks for the BYTES (`inline`), the same trade `shot` and `read` already
make over this socket, and the caller writes them in the directory it owns. The owner's own
`snapshot` keeps the cheap path-writing shape. Widening the staging directory to the box seat was
the other fix available and is the one DIVE-4662 refused: it is the holder of a live session
writing a caller-chosen path.

**And a brokered capture came back CUT.** `session-daemon call` wrote the payload to stdout and
then called `process.exit(rc)`. stdout is a pipe for every caller, a pipe write past the OS buffer
is queued rather than done, and `process.exit` drops what is queued — so a brokered `read` of a
real page surfaced as `jq: parse error: Unfinished string at EOF` on a capture that had actually
succeeded. The client sets the exit code and lets node flush. Graded with a two-megabyte payload,
because every arm whose payload fits in the buffer passes either way.

### Fixed — a ref `wait_for` never waited, and `run` looked at a page nobody let settle (DIVE-4674), browser 1.10.0

Two halves of the same experience: an adapter quoted the refs `tree` printed, and `run` then
said no such element was on the page at all.

**A ref `wait_for` waited for 0 ms.** Both step loops turned a selector into an element with a
ONE-SHOT walk before the switch, so `{"op":"wait_for","selector":"ref=textbox/Add a comment"}`
probed the page once and threw, while the identical step written as a CSS selector polled for
the whole 30-second step timeout inside `page.waitForSelector`. The instruction this plugin
tells agents to prefer was the one that could not wait. A ref `wait_for` now polls the page
until the step timeout, and when it does give up it raises the same message as before, naming
the refs that ARE on the page — the hint an operator reads, and the exit code (`70` on step
one, `1` after) that stops `run` re-reading an artifact nothing wrote to. `fill`, `click`,
`press`, `select` and `upload` deliberately keep the one-shot resolve: an adapter that needs to
wait says so with a `wait_for` step, and a `click` that hovered for thirty seconds would turn
"this is not the page `tree` described" into the same wrong answer half a minute later, inside
a live account.

**`run` had no settle at all.** `tree` and `snapshot` wait 1200 ms after `domcontentloaded`
before looking, because a live application is still assembling itself there; `run` went from
`goto` straight to the next step. Measured on a GitHub issue page, 2026-09-20: the default
`tree` returned 54 nodes and no textbox, `--settle=6000` returned 76 including
`textbox/Add a comment` and `button/Comment` — and `run` was resolving those refs about fifty
milliseconds after load. `run` now takes the same bounded settle after every `goto`
(`FIVEDIVE_BROWSER_RUN_SETTLE_MS`, falling back to `FIVEDIVE_BROWSER_TREE_SETTLE_MS`, default
1200). It is still never `waitUntil: 'networkidle'`: a web app that long-polls never idles, and
waiting for one is what made a `read` hang for 150 seconds on a real box.

**The knob is reachable now.** `tree` takes `--settle=<ms>` like `snapshot`; `run` takes
`--page-settle=<ms>`, spelled with a dash because every other `--key=value` on a `run` command
line is an adapter argument and a placeholder name is `[a-zA-Z0-9_]+`, so a dashed flag can
never eat one. All three carry the value INTO the warm session's request: the daemon is a
long-lived process that cannot see an environment variable set on this command line, which is
why `snapshot --settle` worked on a cold profile and was silently dropped on a served one.

A settle is a floor on when anyone looks, not a fix for a late element — raising it is paid on
every run, while a `wait_for` costs only what the page actually takes. Graded by the T28 family
in `tests/browser_plugin_unit.sh`, through a stub page that answers "not there" N times and then
"there"; the warm half is graded through a real `session-daemon`, and two mutant arms run in
their own copy of the package — one puts the one-shot resolve back and asserts the late ref
becomes a refusal again, the other deletes the asymmetry so every op polls and asserts the ref
`click` stops refusing. That second one is why the choice stated above is a graded claim and
not a comment: `fill`/`click`/`press`/`select`/`upload` keep the one-shot resolve and an arm
counts the looks, so an edit that let a `click` hover for the whole step timeout inside a live
account goes red.

### Fixed — `browser setup` refuses to mint a probe timer for an account the registry does not know (DIVE-4730), browser 1.9.2

`setup` mints `5dive-browser-probe@<seat>.timer`, a per-seat unit that **outlives the
account**. On box 10 (`5dive-exact-swallow`) one has fired every six hours since 2026-09-16
for `agent-mp` — a de-registered account whose unix user survived, one of nine orphans
`5dive doctor --category=registry` already names. It has failed on every fire (the account is
outside the shared group, so it cannot read the box plugin record either) into a journal
nobody reads, and nothing on the dashboard shows it, because the dashboard lists the
**registry**, not `/etc/passwd`.

`setup` now refuses **before the store is made** when the seat is an `agent-*` account the
registry has measured as absent, and names the reap rather than a workaround. The predicate
is narrow in both directions: `agent-*` only (`claude` and operator accounts are not registry
rows and never were), and a registry it could not read or parse **fails open** — a dev box is
not evidence that an account was de-registered. `FIVEDIVE_BROWSER_ALLOW_UNREGISTERED_SEAT=1`
is the documented one-off override.

This landed first as `5dive-ai/5dive-plugins` PR #101, against the copy of `bin/browser` that
DIVE-4691 froze and deprecated on 2026-09-21 — a tree no box upgrades from. The guard is the
same; the repo is the one that ships. #101 is closed as superseded.

### Added — a site login is per BOX and brokered: seats use the box's login (DIVE-4664), browser 1.9.1

Ported from `5dive-ai/5dive-plugins` (registry `browser` 1.9.0, PR #93) by DIVE-4719. This repo was
cut at 1.8.0 on 2026-09-20 and the registry copy kept receiving merges, so the repo the deprecation
notices point at was a strict SUBSET of the copy they deprecate — a box obeying "migrate" would have
removed 1.9.0 and installed 1.8.0. `bin/browser` here is now byte-identical to the registry copy and
the version is 1.9.1, one above it, so `plugin upgrade` can never walk a box backwards. The version
is the only intentional difference; `homepage` already named this repo.

Measured on one box 2026-09-20: the profile store held **fifteen seats and fourteen empty stores**.
Every agent seat was logged out of every site a human had connected through the dashboard, so each
seat that needed a site was another human login — and with one shared site across ~18 seats, up to
eighteen Chromes at ~300–500 MB each, which makes RAM (not the work) the thing that bounds how many
seats can hold a live session.

The store does **not** move and does **not** open up. Group-reading a profile directory is handing
out the credential — anything that can read it can replay the session — so the store stays 0700 to
the seat where every existing login already lives, and there is no migration. What moves is the
session daemon's unix socket: out of the 0700 directory and into a rendezvous
(`/var/lib/5dive/browser-sessions/<seat>/`, `0750` to the box's agent group) where other seats can
**connect to it**. They never open the profile; they ask the process that already holds it. Still
never a TCP port — a loopback debug port is reachable by every seat on the box and CDP is full
control of the browser holding the session.

`status`, `tree`, `run`, `shot` and `read` all work from a brokered seat, with no second login.
`shot` and `read` needed a **render op** the DIVE-4621 daemon did not have: the PNG and the DOM come
back over the socket as bytes from ONE page instant, never as a path for the daemon to write — a
request carrying `--out=` would be the owning seat writing a caller-chosen path, which is the test
rig DIVE-4662 built and explicitly did not ship.

Resolution is **own store first, then the box store**, so a seat that made its own private login for
a site keeps using it; per-seat survives as the opt-in it always was, with no per-site policy table.
Attribution comes from `SO_PEERCRED` on the connection, so the lease and every audit row carry
`holder=<owner> on_behalf_of=<the calling seat>` — the kernel's answer, with nowhere for a request
to sign somebody else's name. Where the caller cannot be named, the rendezvous socket is not opened
at all and the session stays one-seat: losing the broker is a lost convenience, an unattributable
caller driving a live login is not.

Two refusals that used to be one silence: a site the box has no login for still says "no profile —
log in", while a site it HAS a login for with nothing serving it names the owning seat and the
command to start it. Sandboxed seats are outside all of this by construction — `agent create` keeps
them out of the shared group on purpose, and that is their isolation working.

Also fixed while here: `_seat` now resolves from the **effective uid** rather than `SUDO_USER`, so
`sudo -u <seat> 5dive browser …` acts as `<seat>` instead of looking for the CALLER's store while
running as somebody else. The per-site memory claim ships with its rig,
`tests/browser_box_login_bench.sh`, which prints the per-site available-RAM delta and the chrome
process count before and after N brokered seats act on the same site.


### Added — one snapshot per decision: `browser snapshot` (DIVE-4653), browser 1.8.0

Before an agent acts on a page it reads the same three things: what it can click
(`tree`), what the page says (`read`) and what it looks like (`shot`). Each of those
is its own command, and each command is its own browser cycle — probe the session,
open a browser at the profile, load the URL, do one thing, close. Three cycles and
three loads of the same page, for one decision. `snapshot` is those three reads as
ONE cycle: one navigation, one page-side walk that returns the refs *and* the
document, and one screenshot of that same tab. On a served profile it runs inside
the warm browser — the render op the DIVE-4621 daemon did not have.

The second half is correctness, and a faster box does not fix it. Three cycles are
three different page instants: a ref `tree` printed can be gone from the DOM `read`
captured seconds later, and the PNG can show an overlay neither saw. Those files land
in one artifact directory looking like one observation and nothing in them says
otherwise. Here they come from one `page.evaluate` of one tab, so `page.meta.json`
hashes the very bytes the refs were walked out of.

The count is graded deterministically in the unit suite (one launch, one navigation,
one read, against a control that shows the three verbs taking three of each). The wall
clock comes from a rig that ships with the change — `tests/browser_snapshot_bench.sh`,
which anyone can re-run — on a local static page, one box, two iterations, 2026-09-20:
nothing served **6380 -> 3507 ms (1.8x)**, warm daemon **7687 -> 3006 ms (2.6x)**. The
warm three-verb arm is the *slowest* of the four because two of those three verbs stop
and restart the daemon to get the profile; `snapshot` never does. A local page makes
this an upper bound on the ratio for this task shape, not a constant — a real
application spends more time in the page and less in the launch, and the claim that
survives there is the cycle count.

`tree`, `read` and `shot` are unchanged and are still the right verb when one field is
all you want; `read`'s independent `--dump-dom` capture keeps its own provenance.


### Added — a warm browser session: `serve` holds one Chrome and commands attach to it (DIVE-4621), browser 1.7.0

`serve` was an Xvfb and an abandoned Chrome. Because Chrome allows one instance per
`--user-data-dir`, every command that needed the profile had to STOP it, launch a
probe, launch the driver's browser, and start it again — four launches for an
action that is three clicks.

It is now a daemon holding `launchPersistentContext(<the 0700 profile>)` on the
site's display, answering on a unix socket inside that same 0700 directory.
`run` and `tree` attach to it. Never a `--remote-debugging-port`, and the launch
refuses one: a loopback debug port is reachable by every seat on the box and CDP
is full control of the browser holding the session.

Measured by a rig that ships with the change — `tests/browser_session_bench.sh`,
which anyone can re-run — on one box, same task, `run` = goto + fill + click +
the out-of-band verify. A browser served with no daemon (the shape a customer is
in) against the same command warm: **3.1x-6.4x** across three runs. The spread
is box load, and it falls on one side only — the warm median was 1290-1381 ms in
every run, while the served-no-daemon median moved 4047 -> 8656 ms as the box got
busy. That is the point rather than a caveat: what the daemon removes is the
launch, and the launch is the part that costs more the more the box is doing.
Where nothing was being served at all it is 1.4x-2.7x. About 1.0 s of what is
left warm is the liveness probe, not a launch,
and the page is a local static file — a real web application spends more of its
time in the page, so this is an upper bound for this task shape rather than a
constant.

`status` can also read a SERVED profile for the first time: it used to answer
`UNKNOWN (served on :N)`, because probing a held profile needed CDP and CDP
needed a port. The daemon is a third shape — a process that outlives the command
— so the probe goes through it, in its own tab, which is then closed so nobody at
the viewer is navigated away. That command is now ~1.0 s instead of 78 ms of a
non-answer.

The lease is still re-read from disk before every step, by the daemon: it
outlives every caller and serves callers holding different tokens, so the token
travels in the request and the file is what is trusted. A box without the pinned
`playwright-core` still serves — `serve` falls back to launching Chrome directly
and says so in one line. Losing the speed must not lose the browser.
### Added — `5dive browser adblock`: turn ad filtering off for one site (DIVE-4516), browser 1.6.0

Agent Chrome profiles on a managed box now carry exactly one extension — uBlock
Origin Lite, pinned and force-installed by Chrome managed policy — and that same
policy blocks every other extension from being added, including by a human at the
one-time viewer. Some sites break under filtering, so there is a way to turn it off
for one host without turning it off everywhere.

- `5dive browser adblock status` / `sudo 5dive browser adblock off|on <site>`.
- Root, and not by preference: Chrome policy on Linux is machine-level only, with
  no per-user path, so the file belongs to root the way the profile store does.
  `adblock` joins `setup` as the second verb a root caller is NOT dropped out of.
- The mechanism is `ExtensionSettings.<id>.runtime_blocked_hosts`, measured on
  Chrome 153 before it was built on: uBOL Lite filters through declarativeNetRequest
  (the network stack), not through the content-script path that key is documented
  against, and it turned out to stop BOTH. It is total for that host.
- Both `*://host` and `*://*.host` are written. `*://*.example.com` does not match
  `example.com`, so a wildcard-only off switch reports success and leaves the apex —
  the host the seat actually typed — still filtered.
- `/var/lib/5dive/browser/ubol/adblock-off` is the source of truth, not the policy
  file: the nightly root converge re-renders that file, and a host living only there
  would be silently re-filtered at 03:00.
- Only fresh launches were measured, so `shot`/`read` pick a change up on their next
  render and the verb SAYS a live `serve` may need a restart rather than promising it.

### Fixed — a shared `XDG_CONFIG_HOME` made Chrome un-launchable for every seat but the first, and nothing said so (DIVE-4587), browser 1.6.1

Reported from a customer box with ~37 seats (teal-fox, 2026-09-16): every Chrome launch by every seat
but one aborted with `chrome_crashpad_handler: --database is required` and a core dump — rc 133, zero
bytes — so `serve`, `status`, `run`, `shot` and `read` were all dead. Chrome keeps its crashpad
database under `$XDG_CONFIG_HOME/google-chrome/Crash Reports` whatever `--user-data-dir` and
`--crash-dumps-dir` say, and creates it `0700`; 5dive boxes export one shared `XDG_CONFIG_HOME` to
every seat for `gh`/`gcloud`/`aws`, so the first seat to run Chrome owns that directory permanently.
`bin/browser` and `bin/driver-playwright` now drop the variable before launching anything, which gives
each seat its own crash directory under its own home. Dropping the shared export instead was not
available — about twenty other shared configs reach their state through it — and widening the
directory's mode breaks again at the next `0700` subdirectory Chrome creates.

The second half is why it survived for months: `status` printed a quiet `UNKNOWN (probe did not load)`
and exited **0**, the scheduled probe exited 0 without stamping anything, and `doctor` said nothing, so
the box read healthy while the plugin was entirely dead. A probe failure is now classified before it is
reported — the browser is asked for `about:blank` in a throwaway profile — and a browser that will not
start is a loud `BROKEN` state: non-zero from `status`, a refusal at `run` and `shot`, and the one
condition that fails the probe timer. A page that merely did not load stays quiet, as before: a network
blip must not page a person, but a box fault that no amount of re-probing will clear must.

### Fixed — the browser connect-site runbook now follows the shipped bound viewer flow (DIVE-4523), browser 1.5.3

The Claude skill and harness-neutral AGENTS block now carry one byte-identical fenced workflow. It
starts from the dashboard action that registers the relay bind and prefixes the box host, names the
relay's `claude` seat and the upgrade-safe seat-local adapter store, keeps one-time links
non-unfurling, and verifies a login only after revoke → stop → status. The old raw-CLI path could
produce a path with no live bind, target the wrong seat, and poll forever while Chromium held the
profile lock.

The handoff step states DIVE-4493's guard concretely rather than by reference — on Telegram, `reply`
with `format: 'markdownv2'` and the link in a MarkdownV2 code span; elsewhere that surface's
non-unfurling code formatting — and keeps the copy-paste warning and the rule against recording a
live link in a task body, PR, commit, log line or wiki page. `tests/browser_plugin_unit.sh` now
guards those strings in BOTH surfaces, so a rewrite cannot drop them while the bash harness stays
green; previously only `test/viewer-link-unfurl.test.ts` held them, and only for the skill.

`plugins/browser/README.md` no longer says the customer-facing flow ships dark and unlogged-into:
the dashboard tile went to production 2026-09-12 (DIVE-4355) and a human logged into real sites
through real one-time viewers on a managed box 2026-09-14 (DIVE-4464). The RELAY-mode caveat below
it is unchanged and still true.

### Fixed — Telegram previewers spent one-time browser viewer links before the human could use them (DIVE-4493), browser 1.3.1 · telegram 0.5.53 · grok/agy 0.5.21 · codex 0.5.14 · opencode 0.5.12 · pi 0.1.12

All six Telegram adapters now recognize the exact browser-viewer route at their Bot API
`sendMessage`/`editMessageText` boundary. Plain text is sent with a `code` entity, markup output gets
a code span, overlapping URL entities are removed, and previews are disabled. The transport also
adds copy-paste/do-not-return guidance; ordinary URLs and nonce lookalikes are unchanged. The shared
browser workflow carries the same rule for future chat adapters and records that a dashboard may
offer copy-only UI but must never prefetch the credential.

### Added — authenticated browser pages can be read as Markdown with a hash-bound evidence triple (DIVE-4515), browser 1.4.0

`5dive browser read <site> <url>` now reuses the `shot` authentication and profile boundary, then
captures one post-script DOM with Chrome `--dump-dom` and extracts the article through a vendored,
exactly pinned Defuddle 0.19.3 bundle. It writes private `page.md`, `page.html`, and
`page.meta.json` artifacts; the metadata binds the exact DOM bytes by SHA-256 and records URLs,
article fields, links, images, schema.org data, extractor version, Chrome version, and capture
method. `--json` returns metadata plus Markdown, while `browser links` uses the same capture and
prints only the extracted links. Logged-out, cross-site, live-viewer, and profile-directory output
attempts fail before producing evidence, and the read opens no CDP socket.

### Fixed — the dashboard's `browser ls` refused on every box, so the Connect-a-site tile could never list sites (DIVE-4348), browser 1.1.1

Two defects in `bin/browser`, both found on the first real box (exact-swallow, 2026-09-12):

1. **A root caller refused every verb but setup.** The dashboard reaches the plugin through shelld's
   whitelist, `sudo -n /usr/local/bin/5dive browser …` — root, with `SUDO_USER=claude`. `_seat`
   resolved that to `claude`, but `_audit` compared the store's owner to `id -u` (0), so `ls`,
   `status`, `serve`, `viewer` and `viewer-redeem` all exited 77 ("owned by uid 1000, not by you
   (uid 0)") and `GET /server/browser/sites` read every box as unavailable. Root now re-executes as
   the seat (`runuser -u $SUDO_USER`) before any store is touched; `setup` stays root's.
2. **Every seat store was created 2700, and the audit wants 700.** `/var/lib/5dive` is 2750 on every
   box, a directory made under it inherits setgid, and GNU `chmod 700` preserves that bit on a
   directory. `setup` now uses the 5-digit form (`chmod 00700` / `00711`), which clears it. An
   existing box heals on its next daily converge (`5dive-browser-stack-install` re-runs setup).


### Added — browser server mode and a one-time re-auth viewer, so a managed box needs no ssh, no apt and no display (DIVE-4118), browser 1.1.0

DIVE-4021 shipped `5dive browser auth` as "open a real Chromium, and REFUSE without a display". On a
managed 5dive VM there is no display and there never will be, so the only route through that refusal
was `ssh -X` plus `apt install chromium` plus a hand-written adapter JSON. lodar, 2026-09-09: *"thats
too difficult for customers. the point was to make it easy to use for our paid customers on our
managed vm"*.

Server mode is the shape 4021's own design named as the DEFAULT and did not ship. The profile's
Chrome now lives on a persistent Xvfb display owned by the seat, and a person reaches it — to log in
the first time, and again when the site kills the session — through a viewer handed out as a one-time
ticket:

```
5dive browser serve <site>                                   # persistent Chrome on its own Xvfb
5dive browser viewer <site> --bind=<session> [--ttl=600]     # mint a one-time link
5dive browser viewer-redeem <site> --nonce=- --session=<id>  # the relay's gate; consumes the link
5dive browser viewer-revoke <site>                           # kill the view, keep the login
```

`auth` on a display-less box no longer dead-ends: it starts server mode and tells you to ask for a
viewer link. The old refusal survives only where it is true — a box without the server-mode packages,
which now says *which* ones it lacks instead of half-starting. The manifest version moves with the
verbs (1.0.0 -> 1.1.0) because `plugin add` resolves a version-pinned cache path: a fix ships by being
installable, not by being merged.

#### The question 4021 left open: what protects the session WHILE the viewer is open

A viewer onto a logged-in profile is not a screenshot. It is the credential with a keyboard attached,
so the answer is five properties and every one of them fails closed.

1. **Nothing listens off-box.** `Xvfb -nolisten tcp`, `x11vnc -localhost -once`, the websocket bridge
   on `127.0.0.1`. Redemption hands the relay a loopback target; the customer arrives through the
   box's already-authenticated relay, never a port we opened.
2. **The ticket is a nonce we do not keep.** 32 bytes of urandom; the file stores only its SHA-256.
   The raw value exists exactly once, in the line we print.
3. **It is single-use, and the replay branch is a pure refusal.** The spent-state check runs *before*
   the nonce compare, so a dead ticket is not an oracle — and that branch touches nothing, so a replay
   carrying a garbage nonce cannot tear down the live viewer it was refused from.
4. **It is bound to the session that asked.** `--bind` is mandatory; `--bind=local` is the named
   escape for a hand-run. A wrong-session redemption is refused and does not spend the ticket for the
   rightful holder.
5. **The nonce never enters argv.** `/proc/<pid>/cmdline` is readable by other seats, so the nonce
   arrives on stdin and `--nonce=<value>` is refused rather than accepted and hoped about.

Killing the viewer does not kill the browser. The profile is the durable half; the view onto it is the
ephemeral half, which is what lets the TTL be minutes.

#### A link is never issued onto a bridge that is not accepting yet, and the ticket never outlives it

The mint starts `x11vnc` and `websockify` in the background, so "started" and "accepting" are two
different moments — and the product's whole shape is a one-time link handed to a relay that redeems it
at once. `viewer` now waits (bounded, `VIEWER_BRIDGE_WAIT_S=10`) for both loopback ports to be
accepting before it writes a ticket or prints a link, and on timeout reaps and refuses: no link at all
costs a retry, a live link onto a dead port costs the customer their single redemption. The readiness
probe READS `/proc/net/tcp` rather than connecting, because connecting would spend the `-once`
admission the customer was promised. The previous ticket is revoked up front, since a mint that dies
halfway has already killed the viewer that ticket pointed at.

Both windows are then measured from **one clock, stamped before `x11vnc` starts**. `-timeout` is a
length counted from launch; `expires_at` is an instant, and it used to be stamped *after* that wait —
so on a slow bridge the ticket advertised up to ten seconds of life the VNC server had never been
given, and the end of the advertised window was the dead-port failure again from the other end. The
alternative fix (padding `-timeout` by the wait) was rejected on purpose: it leaves a VNC server
accepting a client after its own ticket expired, which is a live credential with no authorization
behind it.

#### A profile directory that already exists is GRADED, not laundered

`auth` ran `mkdir -p; chmod 700; _audit`, so on a directory that already existed the `chmod` repaired
a group-readable profile a moment before the audit that exists to catch it — against the README's own
rule that commands never repair. `_ensure_profile_dir` chmods only what it just created.

#### Evidence

`tests/browser_plugin_unit.sh`: **193 arms, 0 failed**, graded by **23 of 23 mutants killed** rather
than by arm count. Every count below was re-derived in THIS repo at this head — the plugin changed
repositories in DIVE-4202, so carrying forward numbers measured in the old one would be a claim about
a tree that no longer exists.

| mutant, i.e. the way the keyboard reaches the wrong person | suite |
| --- | --- |
| the ticket file keeps the raw nonce (compare adjusted so redemption still works: this isolates "the secret is on disk" from "redemption breaks") | 2 failed |
| redemption does not consume the ticket (a leaked link replays) | 5 failed |
| the expiry check is dropped | 2 failed |
| the session binding is not checked (a pasted link works) | 3 failed |
| a nonce in argv is accepted instead of refused | 2 failed |
| an existing profile directory is chmod'ed instead of graded | 2 failed |
| the package precondition is deleted | 4 failed |
| `x11vnc` loses `-localhost` (it answers every seat on the box) | 1 failed |
| `websockify` binds `0.0.0.0` instead of `127.0.0.1` | 1 failed |
| `Xvfb` loses `-nolisten tcp` (the display becomes a remote keyboard) | 1 failed |
| `x11vnc -timeout` goes back to a constant shorter than the minimum TTL | 3 failed |
| `x11vnc -timeout` is a plausible constant (900) instead of derived from the TTL | 2 failed |
| redemption prints the target but withholds the VNC password | 4 failed |
| the nonce compare is moved AHEAD of the spent-state check (the oracle) | 3 failed |
| `serve --stop` leaves the ticket open (it redeems onto a dead port) | 1 failed |
| stopping the viewer leaves its password behind in the profile | 2 failed |
| the replay branch tears the viewer down (a wrong nonce + a wrong session kills a live view) | 2 failed |
| the ticket is consumed BEFORE the credential read that can refuse | 5 failed |
| the bridge-readiness wait is deleted (a link onto a port nothing is bound to) | 8 failed |
| the up-front revoke is dropped (a failed mint leaves the old link live onto a dead viewer) | 2 failed |
| **new:** `expires_at` stamped AFTER the wait (the ticket outlives its own VNC server) | 1 failed |
| **new:** `-timeout` padded by the bridge wait (the VNC server outlives its own ticket) | 3 failed |
| **new:** the manifest version stays at the one that shipped without these verbs | 1 failed |

There is no X server on a CI runner, so `Xvfb`/`x11vnc`/`websockify` are fakes on PATH — liveness is
still the real PID check, redemption is still the real SHA-256 compare, and the only override is the X
socket *directory*, a path, which cannot make a dead display read as live. The fakes RECORD their argv
and BIND the port they are handed: written the first way they `exec sleep 300` and discarded `"$@"`,
which silently deleted the surface carrying the property this design leads with. Captures are cleared
before the mint that should rewrite them and read through a bounded non-empty wait, and every
"does not contain" assertion over a capture is paired with a control that the capture is non-empty —
an empty file contains no mutant string either, which is how "the flag is absent" and "the file is
absent" rendered identically.

#### Not in this change, and owed

The packaging half is not here: `5dive-api scripts/install/apps.sh` does not yet preinstall
chromium/xvfb/x11vnc/websockify or run `5dive plugin add browser` + `browser setup` at provision time
(DIVE-4238), and the dashboard's Connect/Reconnect tile is not built (DIVE-4239). No real `x11vnc` has
been asked to honour these flags and no human has logged into a real site through a real viewer. Server
mode therefore ships **dark** — reachable by hand on a box that has the packages, not wired to a button.

