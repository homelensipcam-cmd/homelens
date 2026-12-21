# Privacy policy

Last updated: 2026-12-18

This is the single policy page for every Homelens app (Android, iOS, desktop and web).
The in-app copies of the same facts live under **Settings → Privacy and legal**.

Contact: the support contact shown on this app's Google Play store listing; the
in-app copy under Settings → Privacy and legal opens the same page.

---

## 1. What this app is

Homelens turns a phone, tablet or computer into a private camera that you watch from your
own devices. There is **no account, no sign-up and no cloud storage for your video**.
Media goes directly between the devices you pair. To find each other they use a small
signaling service: the app ships with a default node operated by the developer, and you
can replace it with your own (§2). The only advertising is what §2 describes: occasional
sponsored cards inside the monitor's camera and recording lists, one ad after a completed
pairing, one banner on the camera console, and an optional rewarded ad that grants
relay access. There is nothing to log in to because we never receive anything to log in
with.

## 2. Video, audio and detection results

Live video, live audio, intercom audio, detection results and playback requests travel
**directly between your own devices**, peer to peer, encrypted with DTLS-SRTP.
They are **never stored on any server**. When a direct path is impossible (§2, TURN)
the encrypted media is relayed, never decoded, and never written to disk.

- **Signaling.** A signaling server exchanges connection-setup messages (who is calling
  whom, and the encrypted session description). It never sees media. The app ships with a
  default rendezvous node (`rdvd`, one UDP port) operated by the developer, so remote
  viewing works out of the box; you can point it at your own self-hosted node instead.
  It relays only end-to-end encrypted setup messages it cannot read, and its registration
  state is bounded and in memory only. Because it terminates the connection, it does see
  the camera and monitor ids and the source network address — never the media, the
  pairing key, or the content of a notice.
- **TURN (optional).** If a direct path is impossible (for example two mobile networks
  behind carrier-grade NAT), the rendezvous operator may configure coturn or Cloudflare
  Realtime TURN. The rendezvous node (`rdvd`) alone holds that provider's long-term
  coturn secret or Cloudflare API token. A confirmed rewarded ad grants the monitor
  ten minutes of access; while that entitlement is valid, the monitor requests a
  short-lived `TurnLease` only when it has no reusable sealed cache entry. The node encrypts the result under the camera-issued
  wake capability, and the monitor forwards only that opaque, authenticated proof to the
  camera inside the pairing-key-encrypted offer. The TURN service relays DTLS-SRTP packets and cannot read video or
  audio. Rewarded node relay is capped at 1 Mbps by the authenticated lease and is
  closed when the ten-minute entitlement expires; later attempts return to direct ICE.
  The app never receives or displays a provider secret and never mints long-term
  TURN credentials. A user may instead store their own static URL, username and
  credential. Rust encrypts those values at rest and sends them to the paired
  camera only inside the pairing-key-encrypted offer; this custom TURN is optional
  and does not disable direct ICE.
- **Server settings stay on the device.** Rendezvous configuration, rewarded entitlement,
  reusable short leases and optional user-owned static TURN credentials are encrypted
  at rest under the device keystore. The shell does not keep a separate TURN credential
  or entitlement copy.
- **Rendezvous TURN metadata.** To authenticate and rate-limit issuance, `rdvd` sees the
  camera id, monitor id, request/session id, source address and issuance/provider outcome.
  Its bounded dedup/rate state is in memory only. It cannot read the pairing-PSK encrypted
  Offer/Answer, the short lease as forwarded inside that signaling payload, or any media.
- **On-device detection.** Object and sound detection run entirely on the device that
  captures them. Frames and audio are not uploaded for analysis.
- **Event notifications.** When the camera's own detection configuration fires, the
  monitor shows a notification. It is composed on the monitor from the detection result
  that already travelled between your paired devices — text only, no new destination and
  no extra upload.
- **Background notifications (optional).** To reach a monitor whose app is not open, the
  monitor registers a system push address (Firebase Cloud Messaging on Android, Apple Push
  Notification service on iOS) and the camera hands the notice, **encrypted with your
  pairing key**, to the rendezvous server it already stays connected to, which forwards it
  to that push provider. The server and the push provider see only the address, the camera
  and monitor ids and ciphertext — no labels, no clip, no media. Decryption happens on the
  monitor. A rendezvous server without push credentials forwards nothing.
- **Advertising.** The monitor shows sponsored cards served by Google AdMob (some
  of them are supplied by Meta Audience Network bidding through AdMob mediation):
  at most one per five items inside the paired-camera list and the recordings list (the
  continuous-recording card is one of those items), and one full-screen ad after a
  completed pairing. Only an empty list carries none. The camera console carries one
  **banner** docked below its content. The monitor may also offer an optional **rewarded
  ad**: watching it to the end grants ten minutes of relay access (see the TURN bullet
  above), and declining it leaves direct connections unchanged. Requests are made only
  after you accept this
  policy and only where Google's User Messaging Platform (UMP) says consent allows it;
  in the EEA/UK a consent form is shown first and *Settings → Privacy and legal → Ad
  privacy settings* reopens it. The ad request carries your advertising ID and coarse
  device information so an ad can be chosen — video, audio, frames, detection results
  and recordings are never part of it. Turning *Personalized ads* off (or withholding
  consent) requests non-personalized ads only. Ads never appear over live video,
  playback, the pairing scanner, the capture controls or the settings page. A banner is
  a fixed-size view that plays no audio until you tap it, so the camera console can
  carry one without taking the audio focus away from the microphone or the recording;
  nothing larger ever appears in the camera role.
- **Sharing the app (optional).** The monitor can share the app's Play listing through the
  system share sheet. The link carries a short random share code minted on this device.
  If somebody installs the app from that link, the **installing** app reads the code back
  from Play's install referrer and writes one record to a Cloud Firestore collection
  named after that code: a timestamp, the platform (`android`) and a SHA-256 hash of the
  phone's Android device identifier. That identifier is scoped by Android to this app's
  signing key and the device, which is what keeps one phone from counting twice after an
  uninstall and reinstall; the raw identifier never leaves the device, and a factory
  reset starts a new record. The sharing app counts those records and credits ten
  minutes of relay access per counted device, up to 100 devices. Nothing identifies a
  person — no account, no contact, no advertising id is involved, and no record is
  written before you accept this policy. A build without a Firebase project cannot count
  installs, and then shares the plain link without promising any time.

## 3. Data stored on your devices

| Data | Where | Why |
| --- | --- | --- |
| Recordings, thumbnails, event clips | Camera device (app-private storage) | The camera role records what it sees |
| Photos and clips you export | Your system gallery | You asked for a copy |
| Paired cameras, pairing keys, invitations | Each device (app-private database) | So devices can reconnect |
| Settings (bitrates, detection labels, retention budget, language) | Each device | Your preferences |
| Camera identity (random id minted on first launch) | Camera device | So a monitor can address this camera |
| Diagnostic logs | Each device only | Troubleshooting via the device's own log |
| Short-lived TURN lease | Process memory of the paired devices during that connection | Let both WebRTC peers use exactly the same relay credential |

We hold none of your media. The default signaling node keeps only bounded, in-memory
registration and lease-issuance state; there is no server-side copy of your recordings
to lose.

## 4. Crash reports, diagnostics and advertising

Four things can leave the device, and all only after you accept this policy:

- **Crash and ANR reports** go to Sentry, the crash-reporting service this build is
  configured with. A report contains the stack trace, the app version and build number,
  the OS version, the device manufacturer and model, this installation's random id, and
  — for a native fault — the Rust panic message and native backtraces. It does **not**
  contain video, audio, frames, detection results, recordings, your name, your e-mail or
  your network address. There is no account to link it to.
- **Two anonymous counters** record whether the app gets as far as working:
  `ipcam.funnel` (at most once per install per stage: install, role chosen, camera
  paired / pairing code shown, first frame / viewer joined, and — the one that matters
  for reachability — monitor link failed / failed because a direct path needs a relay)
  and `ipcam.session` (once per launch). They carry the stage name, the age of the
  installation in days and this installation's random id — nothing else: no content, no
  video, no network address.
- **Advertising requests** go to Google AdMob (Android and iOS alike): the feed
  cards, the post-pairing ad and the rewarded ad from the monitor role, plus the
  muted banner docked on the camera console — and only once UMP confirms consent
  (see §2). The sponsored cards, the post-pairing ad, the
  camera-console banner and the optional rewarded ad all use the same request path. A
  request carries the advertising ID (unless you
  reset or delete it in the system settings), coarse device and app information, and the
  ad unit id — never video, audio, frames, detection results, recordings, your paired
  camera list or your network address. AdMob and the ad networks it mediates may use the
  advertising ID to select and measure ads; turning *Personalized ads* off requests
  non-personalized ads instead. The same request is also bid on by Meta
  Audience Network through AdMob mediation; when Meta wins an auction it receives the
  same advertising ID and coarse device/app information — never media — under the same
  consent (UMP is not on the IAB vendor list for Meta, so AdMob passes an Additional
  Consent signal).
- **Developer announcements.** A maintenance window or a known outage is announced
  through the same push service that carries background notices: the app subscribes to a
  public topic (`homelens-notice`) and the developer's own rendezvous node publishes one
  message to it. The topic is a broadcast — it carries no account (there is none), no
  camera or monitor id and nothing of yours, and the push service sees only the topic name
  and the message text. The message holds the announcement text and, when the developer
  opts in, a flag asking for a system notification on the separate *Announcements*
  channel; without that flag only the home-screen banner changes. Nothing is fetched from
  a web site, no identifier is attached, and neither the subscription nor any message
  happens before you accept this policy. Turning *Settings → General → Announcements* off
  unsubscribes from the topic, so nothing further arrives and any posted notification is
  removed. Delivery is best effort: a device that is offline or has the app force-stopped
  may miss an announcement entirely.

Crash reporting is **on by default once you accept this policy** and can be switched off
at any time under *Settings → Privacy and legal → Crash reports*. Switching it off stops
both the reports and the counters immediately (the native crash handler is turned off in
the same step). Nothing is sent before you answer the first-run screen.

Diagnostic logs are separate and stay on the device: on Android and iOS the app keeps a
rotating log file (at most 50 MB) with connection state, codec/bitrate numbers, model tier
and error messages from both the Rust core and the app itself, alongside the live
`logcat`/console output. They are **never uploaded automatically**. The only ways they
leave the device are the ones you start: *Settings → Support → Send feedback*, which
attaches a recent slice of the logs (about 15 MB compressed) to an email or share, and
the prompt shown after the app has crashed, which sends the same bundle only if you
confirm it. A support bundle may contain the device model, OS version and local network
addresses — send only what you are comfortable sharing. "Erase local data" deletes the
log files with everything else.

## 5. Permissions and why each is needed

| Permission | Used by | Purpose |
| --- | --- | --- |
| Camera | Camera role, QR scanner | Capture video; scan a pairing code |
| Microphone | Camera role, intercom | Record the audio track; talk to the camera |
| Notifications (Android 13+) | Camera role, monitor role | The required foreground-service notification; event alerts |
| Local network (Android 17+) | Every networked role | Open LAN sockets so paired devices can reach each other |
| Photos / media (Android ≤ 9 only) | Photo and clip export | Write to the gallery; newer versions use MediaStore without it |
| Advertising ID (Android, install-time) | Monitor role | Select and measure the sponsored cards, the post-pairing ad, the camera-console banner and the optional rewarded ad; requests are made only after consent |
| Battery optimisation exemption (optional) | Camera role | Keep recording while the screen is off |

Nothing is requested before you accept this policy, and nothing is requested by a role
that does not need it. The advertising-ID permission is granted at install time rather
than prompted for, and it is only read by the ad SDK after consent.

## 6. Third-party components bundled in the app

The app contains no third-party analytics or social SDK, and no attribution SDK. The
one attribution it performs is its own share-code count (§2), written directly to
Cloud Firestore. The network
endpoints it talks to on its own are the crash reporter (only after you accept this
policy), an ad request to Google AdMob (and its mediated partner Meta
Audience Network; monitor placements plus the muted
camera-console banner; only after consent allows it), the share ledger when you use the share sheet (only after you accept this
policy), and the rendezvous server the devices connect through (which may issue short-lived TURN
leases and also forwards sealed background notices to FCM/APNs). The optional TURN
provider is coturn or Cloudflare Realtime TURN; only `rdvd` calls its issuance interface.
The complete list
is also shown in-app (**Settings → Privacy and legal → Third-party components**).

| Component | Purpose | Licence |
| --- | --- | --- |
| Kotlin, Jetpack Compose, kotlinx.serialization | App runtime and UI | Apache-2.0 |
| AndroidX Media3 (ExoPlayer) | Recording and video playback | Apache-2.0 |
| AndroidX CameraX | Camera capture and preview | Apache-2.0 |
| ML Kit Barcode Scanning | QR scanning, on-device | Google ML Kit Terms |
| ZXing core | QR encoding/decoding | Apache-2.0 |
| LiteRT / ONNX Runtime | On-device object and sound detection (LiteRT on Android, ONNX Runtime on desktop) | Apache-2.0 / MIT |
| YOLOv9 weights (LibreYOLO ONNX repack) | Detection model | MIT |
| libwebrtc (WebRTC; bundles BoringSSL, abseil, Opus, libsrtp) | Encrypted peer-to-peer media | BSD-3-Clause / Apache-2.0 |
| Sentry | Crash and ANR reports, and the anonymous install/retention counters (opt-out) | MIT |
| Google AdMob / User Messaging Platform | Sponsored cards in the monitor's camera and recording lists, one ad after a completed pairing, one banner docked on the camera console, an optional rewarded ad that grants ten minutes of relay access, and the GDPR/TCF consent form that gates them; never started before you accept this policy and never larger than a banner in the camera role | Google Mobile Ads SDK Terms |
| Meta Audience Network (via AdMob mediation) | Bids for the same sponsored placements as Google AdMob; receives the advertising ID and coarse device information on an ad request, never media | Meta Audience Network Terms |
| Firebase Cloud Messaging (Android) / Apple Push Notification service (iOS) | Background event notices: the camera seals the notice with the pairing key, the push service carries ciphertext only. Also carries developer announcements, which are a public broadcast on a topic (no identifier attached) | Apache-2.0 / OS service |
| Play install referrer / Cloud Firestore (Android) | Share-code counting: reads the referrer of the Play link this install came from and stores one anonymous record (timestamp, platform, hash of the Android device identifier) per counted device | Apache-2.0 / Google Cloud Terms |

ML Kit runs on-device: no image or barcode leaves the phone for scanning. Model weights
are compiled into the app; nothing is downloaded at runtime.

## 7. Retention and deletion

- **Recordings** stay on the camera device until the retention budget you set evicts the
  oldest footage, or until you delete them. The app always keeps at least 2 GiB free.
- **Erase everything now:** *Settings → Privacy and legal → Erase local data* deletes all
  recordings, thumbnails, photos and exported clips this app stored, every paired camera,
  pairing key and invitation, the settings and the signaling configuration. It runs on
  the device and cannot be undone. The camera identity and your acceptance of this policy
  are kept so the device can pair again without reinstalling.
- **Uninstall** removes the app's private storage, including the pairing database and the
  privacy consent, so a reinstall starts from the first-run screen again.
- **The share ledger** (only if this install came from somebody's share link) is a
  create-only record: the app cannot edit or delete it, and because it is keyed to a hash of
  the device identifier it is not duplicated by a reinstall either. To have it erased, use
  the support contact on the app's store listing.
- There is no durable media or lease copy to delete: the default node holds no media and
  keeps only its bounded registration/issuance coordination state
  in memory, and does not persist TURN leases; it forwards one sealed notice and forgets it. Ad
  requests are not stored by us; to clear the advertising ID that ad networks may have
  associated with this device, reset or delete it in the system settings (Android:
  *Settings → Security & privacy → Privacy → Ads*, or
  *Settings → Privacy → Ads* on older versions; on iOS the identifier behind the
  ads is governed by the tracking prompt the app asks once, after the policy
  gate — *Settings → Privacy & Security → Tracking*).

## 8. Your rights if you are in the EEA, the UK or Switzerland

This section applies if data protection law in the European Economic Area, the United
Kingdom or Switzerland covers you. This policy is published in English only.

**Who is responsible.** The developer of this app, reachable through the support contact
published on this app's Google Play store listing, is the controller for the small amount of
data that leaves your device: crash and ANR reports plus two anonymous counters sent to
Sentry, the share-code install record written to Cloud Firestore when this install came from
a share link, and ad requests sent to Google AdMob (monitor placements plus the
muted camera-console banner) after you accept this policy and the consent form
allows them. Everything else described in §2 and §3 stays on
your own devices, except that the default signaling node (and any node you configure
yourself) processes the camera and monitor ids and the source network address in memory for
routing, rate limiting and abuse prevention — it holds no media and no account, so there is
nothing else for us to hold, disclose or transfer.

**Legal bases.**

| Processing | Legal basis |
| --- | --- |
| Crash and ANR reports, and the anonymous install/retention counters (you can turn these off in *Settings → Privacy and legal*) | Our legitimate interest in keeping the app working and diagnosing defects (Art. 6(1)(f) GDPR) |
| Serving sponsored cards, the post-pairing ad, the camera-console banner and the optional rewarded ad, including reading the advertising ID | Your consent, collected through Google's User Messaging Platform form (Art. 6(1)(a) GDPR); the form also lets you choose non-personalized ads or refuse |
| Security and abuse prevention on the signaling side (rate limits, bounded in-memory state) | Our legitimate interest in operating the service (Art. 6(1)(f) GDPR) |
| Counting installs of a share link so the person who shared it gets relay time (only when this install came from such a link) | Your consent, given at the first-run gate; no record is written before it |

We do not carry out automated decision-making that produces legal effects about you, and we
do not build profiles about you. There is no account, so we cannot identify you as an
individual beyond the random per-install identifier the app generates locally and, in a
share record, a hash of the device identifier used only to avoid counting one phone twice.

**Your rights.** Subject to the conditions in the GDPR, you may request access to the
personal data we hold about you, rectification of inaccurate data, erasure, restriction of
processing, and portability of the data you provided; you may object to processing based on
our legitimate interests, and you may withdraw consent at any time without affecting the
lawfulness of processing carried out before the withdrawal. You also have the right to lodge
a complaint with a supervisory authority in the country where you live, work or where the
alleged infringement took place.

**How to exercise them.**

- Erasure and portability of the data on your devices: *Settings → Privacy and legal →
  Erase local data* (§7) deletes it immediately and irreversibly; exported photos and clips
  live in your system gallery, which you control.
- Withdrawing ad consent, or switching to non-personalized ads: *Settings → Privacy and
  legal → Ad privacy settings* reopens the consent form; a build with no ad unit carries no
  ad SDK at all.
- Turning off crash reporting: *Settings → Privacy and legal → Crash reports* stops the SDK
  and closes the client, so no further events are sent.
- Anything else, including a request about crash reports already delivered: use the support
  contact above. Sentry keeps events for the retention period configured for the project and
  then deletes them automatically.

**International transfers.** Crash reports are processed by Sentry in the region configured
for our project. Ad requests go to Google, which operates globally under its own safeguards
(Standard Contractual Clauses and the EU–US Data Privacy Framework where applicable). No
other data leaves your devices.

## 9. Your rights in California and other US states

This section applies to residents of California and of other US states with a comprehensive
consumer privacy law. This policy is published in English only.

**What we collect and why.** In the past twelve months the app has collected the following
categories, and only after you accept this policy: identifiers (a random per-install
identifier, a hash of the device identifier in a share record, the push address when
background notices are enabled, and the advertising ID on ad builds), internet or network
activity (crash and ANR reports, and a five-stage install/retention counter), and device or
app information attached to those reports. We do not collect government identifiers,
precise geolocation, biometric data, health data, or the contents of your communications.

**Sale and sharing.** We do not sell personal information for money. On builds that carry an
ad unit, the advertising ID is disclosed to Google AdMob (and to Meta
Audience Network when it wins a mediated auction) for cross-context behavioral
advertising, which California law treats as "sharing" for targeted advertising. That
disclosure happens only after you accept this policy **and** the consent form permits
personalized ads.

**How to opt out of sharing.**

- Choose non-personalized ads or refuse in the consent form, and revisit it at any time
  through *Settings → Privacy and legal → Ad privacy settings*.
- Use a build with no ad unit (all four ad slots empty in the deployment configuration): the ad
  SDK is not initialized and no advertising ID is read.
- Reset or delete the advertising ID in the system settings (Android: *Settings → Security &
  privacy → Privacy → Ads*, or *Settings → Privacy → Ads* on older versions).

**Your rights.** You may request to know what we collected and to whom it was disclosed, to
delete it, to correct inaccurate data, to opt out of sale or sharing as described above, and
to receive a copy of the data you provided. We do not collect sensitive personal information
and do not use it for purposes that would require a "limit use" request. We will not
discriminate against you for exercising any of these rights.

**How to exercise them.** *Settings → Privacy and legal → Erase local data* deletes
everything the app stored on the device (§7). For crash reports already delivered to Sentry,
or for any other request, use the support contact published on this app's store listing; we
respond within the time the applicable law requires. Because there is no account and the
per-install identifier is random, we may ask you to send the identifier shown in the app's
settings so the matching reports can be located.

We do not knowingly sell or share the personal information of consumers under 16, and the
app is not directed at children (§10).

## 10. Children

The app is a general-purpose camera tool, not directed at children, and it collects no
personal data from anyone who uses it as a camera. There is no account and no
user-generated content feed. Because the ad SDK is present, the app also does not tell ad
networks that it is aimed at children (`setTagForUnderAgeOfConsent(false)`); if you need a
child-directed deployment, use a build with no ad unit.

## 11. Changes

Material changes to this policy are published on this page with a new "last updated"
date. The app links here, so the version you can read is always the current one.

## 12. Contact

Questions, deletion requests or licence enquiries: the same store-listing support contact
(the in-app copy under Settings → Privacy and legal covers the same facts).
