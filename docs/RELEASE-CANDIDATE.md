# Culinary Academy V2 — release candidate runbook

Status: development candidate, NOT approved for deployment or commercial use.
Baseline: d16ef587a651cdfd902fd3065f072b3bffb90349.
Branch: v2-admin-development. Original main, original database and original Stripe webhook are out of scope.

## Evidence recorded
- Workflow 45852503936: application, disposable PostgreSQL and mocked desktop/mobile browser jobs passed.
- Workflow 45852706858: application and database passed; browser pending at review.
- Earlier separate V2 sandbox: registration, test checkout, active entitlement, lesson completion and immediate cancellation verified.
- These results do not prove real media storage, production security, or full real student-to-certificate integration.

## Level 1 local acceptance

Use the repository's Node 22 and npm 10 versions, a local PostgreSQL 17 server and client on `PATH`, and a non-root shell. Install the locked app dependencies and the same Playwright version as CI. Use `CHROMIUM_PATH` if Chromium is already available.

```bash
npm ci --ignore-scripts
npm install --prefix /tmp/academy-browser --no-save --ignore-scripts playwright@1.58.2
/tmp/academy-browser/node_modules/.bin/playwright install chromium
NODE_PATH=/tmp/academy-browser/node_modules bash tests/level-1-acceptance.sh
```

The runner uses port 55471 on loopback. Set `LEVEL1_ACCEPTANCE_PORT` if that port is occupied. It starts a new cluster with synthetic Auth and Storage fixtures, checks the database is the one it created, replays the migrations and removes the cluster on exit.

- The video handler tests cover paid access, signed-out and unpaid denials, and caption replacement. The desktop and mobile browser tests exercise playback and a timed cue using a synthetic clip.
- The database tests cover assignment changes, rubric persistence and competency in all four Level 1 modules. The application tests retain the published-lesson requirement. The browser follows issuance, repeat download, MFA-protected revocation, and public verification.
- The database tests check one notice per persisted certificate, lease ownership, retry backoff, and terminal delivery state. The worker test simulates a provider accepting a message before losing its response and confirms that the retry uses the same delivery key and is accepted only once.

Hosted playback and captions for the 17 presenter videos, plus live transport behaviour, require separate private acceptance.

## Hosted Level 1 preflight, 30 December 2026

- All 17 signed-off videos were available in HeyGen. The 16 generated clips have a separate subtitle file. The approved L1-16 edit has captions in the picture and is saved as HeyGen Library item `c8204fd3-e6a0-4d9e-a01e-210d2fb07d4b`, revision 1.
- The current V2 Test Netlify deploy is `6b083db6099cf3e8155b7a99`. Its public configuration points to Supabase project `wltgzehmwwxsmtquuyzl`. A POST to the private video function returned HTTP 404. Neither connected Supabase account could access that project.
- The separate connected Culinary Academy Staging project (`yvpbkhhxwtmkxskhzvtx`) has zero lessons and lacks the video mapping table and private video bucket. The hosted lesson mappings and learner playback remain unverified.
- The local candidate `5e307bd` passed all 82 application tests, the build with Node 22.16.0 and npm 10.9.2, and the portal and curriculum browser suites in Desktop Chrome and a Pixel 5 emulation. Browser playback and captions used a synthetic clip. An isolated PostgreSQL 17 instance replayed all 21 migrations and passed the integration and checkout and subscription concurrency checks.

### V2 Test cutover preflight after reconnect

- Read access to `wltgzehmwwxsmtquuyzl` is confirmed. The current deploy at `40d4600` still returns HTTP 404 for the video endpoint. The hosted database has the first 10 migrations ending at `20261126141512`; the tested candidate has 11 more. The caption migration depends on the audit columns introduced by `20261126151000`.
- All 17 Level 1 mappings point to objects in the private bucket. Seven lessons are published. L1-01, L1-03, L1-04, L1-14, L1-15 and L1-16 still point to their original uploads.
- The six approved MP4s were prepared for upload. L1-01, L1-03, L1-04, L1-14 and L1-15 have separate WebVTT files. L1-16 uses the approved copy with burned-in captions.
- A disposable PostgreSQL 17 rehearsal restored a dump of a synthetic database at the hosted migration level. Applying the 11 pending migrations to the restored copy preserved the account, subscription, lesson progress, lesson rows, original video mapping, private bucket configuration and audit record. The caption function worked for the service role and was unavailable to the authenticated role. The hosted backup remains blocked by a refused connection to the Session pooler on port 5432.
- All six approved MP4s played and sought in the local learner player in Desktop Chrome and Pixel 5 emulation. The five separate WebVTT files loaded and displayed timed cues. L1-16 was tested with its existing burned-in captions. The test used simulated sign-in and private storage responses, so hosted playback still needs acceptance.
- Before cutover, confirm a recoverable V2 Test database backup. After deploying the tested code and reviewed migrations, upload the six files as new private objects and attach them to their existing lesson IDs. Keep the earlier objects available for recovery. Verify the published lessons with a test learner and check the draft clips with an administrator. Publishing the draft lessons is a separate editorial step.

## Gate A: engineering (before requesting deployment)
- [ ] All jobs green on exact candidate SHA; record run URL.
- [ ] Verify actual service_role grants, supervisor assignment locking, revoked permissions, cancellation/attachment races.
- [ ] Verify cleanup candidate age, path identity, attached exclusion, deletion response and retries. Keep ACADEMY_ENABLE_EVIDENCE_CLEANUP unset/false until real storage tests and retention review.
- [ ] Verify certificate eligibility and issuance concurrency; check REST pagination and complete module coverage.
- [ ] Verify lesson import preview against existing titles; preserve lesson IDs and progress; approve content separately.
- [ ] Review all 50 draft lessons with qualified culinary/food safety reviewer.
- [ ] Record unresolved issues, owners and evidence. No self-approval of unresolved high-risk findings.

## Gate B: isolated test deployment (explicit owner approval)
Target only Culinary Academy V2 Test, Supabase project wltgzehmwwxsmtquuyzl, Netlify culinary-academy-v2-test. Confirm project identifiers and branch before any mutation. Stripe remains test mode.
1. Confirm Netlify credits and test environment access. Do not purchase credits automatically.
2. Record current published deploy ID, Git SHA, migration history and counts of accounts, subscriptions, progress, attempts and certificates. No secrets or personal records in public Git.
3. Obtain a recoverable backup and rehearse restore in disposable environment. If unavailable, stop before migration.
4. Compare hosted migration history with staged SQL; reconcile differences explicitly. Never blindly replay baseline or reset hosted database.
5. Apply only reviewed pending migrations, verify grants and preservation counts, then publish exact approved SHA.
6. Run sandbox smoke tests. Stop on unexpected changes, failed migration, missing entitlement or cross-user access.
7. Rollback application to recorded deploy only if compatible with migrated schema. Database recovery requires separately reviewed plan; avoid destructive down migrations. Preserve new records and reconcile Stripe test state.

## Gate C: acceptance test script (separate synthetic student and supervisor)
| Scenario | Expected result |
|---|---|
| Register, confirm email, reset password | Account accessible only to owner |
| Unpaid account | Lessons locked |
| Test checkout and webhook | Active access; no duplicate subscription |
| Complete lesson and refresh | Progress persists |
| Load approved structured lesson | Correct content, drafts hidden |
| Play a private lesson video as an authorised learner | Short-lived link, captions match the attached clip and can be toggled |
| Try video access while unpaid or signed out | Video link and captions withheld |
| Save reviewed English WebVTT captions with administrator MFA | Captions appear for the current clip and are withheld if that clip is replaced |
| Submit practical and attach JPEG/MP4 | Private evidence, size/type enforced |
| Interrupt, retry, cancel upload | Recovery works; cancelled file cannot attach |
| Other student accesses evidence | Denied |
| Supervisor with MFA and allocation | Assigned work only; rubric recorded |
| Reassign/revoke supervisor | New access denied to former supervisor |
| Theory score below 80 then at least 80 | Fail then pass; history preserved |
| Missing practical or lesson | Certificate denied |
| All requirements met | PDF issued once; public verification omits personal data |
| Cancel membership | Access follows paid period; existing certificate downloadable |
| Cleanup in isolated test with synthetic cancelled file | Only eligible object removed; attached evidence preserved |
| Mobile, keyboard and accessibility | Usable without horizontal overflow or inaccessible controls |

Record pass/fail, timestamp, candidate SHA, anonymised evidence and defect ID. Repeat failed scenarios after fixes. Do not use real customer records.

## Gate D: commercial approval
Private repository and rotate exposed assessment bank; complete legal trader details, support email, domain, age policy, privacy retention, tax and consumer subscription review; implement durable terms acceptance and required notices; verify monitoring, recovery and payment failure paths. Obtain separate approval for live Stripe and production environment. No accreditation claims before approval by an accreditor. Revisit Institute of Hospitality endorsement, CPD and approved qualification partner routes after build acceptance; verify current criteria and costs before applying.


## Administrator learner performance

In the MFA-gated administrator dashboard, open **Learner performance** and enter the account UUID from **Student accounts**. The development report shows the newest 20 lesson completions, 20 theory attempts and 20 practical submissions for that learner, with an explicit notice if older records exist. It excludes raw evidence, answers and feedback, and logs the lookup in the administrator audit trail. Verify with synthetic accounts on the V2 test deployment before rollout.

## Certificate and notification acceptance

Local verification covers certificate eligibility and issuance, existing PDF download and the PDF verification link. The verifier distinguishes valid, revoked, missing and invalid numbers, and shows no recipient identity. Test the complete journey on the private V2 platform using a synthetic learner, including administrator revocation and a subsequent verification.

Notification retry tests use a simulated transport. A hosted check still needs an approved sender and test recipient. Confirm the deployed test build can queue one certificate event, suppress an ineligible recipient and reconcile an ambiguous provider response without duplicate delivery.

## Local acceptance evidence for the guided practice and supervisor increment

- PostgreSQL 17.12 replayed all 19 migrations in a loopback-only cluster with synthetic Auth and Storage fixtures. The database integration suite and both checkout and subscription lease concurrency checks passed.
- A custom-format dump containing a synthetic lesson restored into a second isolated database. The fixture was present and the database integration suite passed after restore. No hosted backup or restore was attempted.
- Guided practice is off by default. Its API requires current membership and a matching approved, published catalogue lesson. The supervisor queue requires MFA and allocation. It can filter by learner UUID and loads the oldest pending work first.
- The internal reviewer shows Level 2 and 3 recipe and method materials, plus all 15 draft Level 3 presenter scripts and visual directions. Two teaching recipes were expanded. Chef review and kitchen trials remain pending.

## Curriculum re-import

The administrator preview groups new drafts, changes to unapproved drafts, differing approved versions that will be retained, and identical drafts. Re-import leaves approved versions and identical drafts intact. A proposed revision to approved content requires a separate, explicit review workflow. Apply the approval-preserving migration in the authorised test environment before enabling curriculum import there. The API checks for that migration before submitting an import.

The PostgreSQL 17 fixture replayed all 20 migrations. Its re-import regression covered stable lesson IDs, published status, learner progress, a private video mapping, and the original approval and timestamp. The checkout and subscription lease concurrency checks also passed.

Before hosted acceptance, verify signed-in playback, captions and accessibility for all 17 private videos and exercise the learner, supervisor and administrator journeys against the approved private test build. An approved test sender is needed for live transport acceptance. Keep the private question bank, commercial release and external qualification approvals gated.

Apply the additive caption migration in the approved test environment before saving captions. Existing videos continue to play with their existing mappings. Use the [curriculum review register](CURRICULUM-REVIEW-REGISTER.md) to record the caption review for each clip.
