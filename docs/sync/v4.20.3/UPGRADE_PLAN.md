# Upstream sync plan: v4.19.1 → v4.20.3

Fork base: `sync/v4.19.1` (HEAD `369223c4fc`). Target: upstream tag `v4.20.3`
(`bd8fd880b4`, 2026-12-02). Scope: 282 commits, 2,430 files, 24 new
migrations.

Goal: take all upstream changes without regressing AMB (Apple Messages for
Business) or the fork's UI customisations.

> **This sync is not a repeat of v4.19.1.** Upstream moved from **Rails
> 7.2.3.1 to Rails 8.0.5.2** in this window, upgraded administrate 0.20 → 1.0.0,
> rewrote the dashboard i18n loader, and dropped several gems the fork still
> assumed. Treat Phase 2 and the Rails 8 boot as their own milestones: nothing
> in the conflict zone can be judged until the app boots on Rails 8.

Generated inputs live next to this file:

| File | Meaning |
|---|---|
| `upstream_changed_files.txt` / `upstream_diff_namestatus_*.txt` | 2,430 files changed upstream v4.19.1→v4.20.3 |
| `conflict_files.txt` | 69 files changed by BOTH upstream and the fork (vs v4.19.1) — the real merge surface |
| `amb_hot_files.txt` | 39 files AMB depends on: 32 conflict files that reference AMB plus 7 upstream-only files listed below |
| `conflict_non_amb_files.txt` | 37 conflict files without AMB refs (infra, models, misc fork edits) |
| `upstream_deletions_renames.txt` | 95 deletes/renames — check the fork for dangling references |
| `new_migrations.txt` | 24 new migrations (20261006 → 20261125) |
| `upstream_only_files.txt` | 2,361 files upstream changed and the fork did not — safe bulk checkout (Phase 0+1) |

The 7 upstream-only AMB dependencies in `amb_hot_files.txt` are new upstream
files that AMB's message and attachment paths now flow through:
`app/models/concerns/conversation_message_activity.rb`,
`app/models/concerns/inbox_csat.rb`,
`app/services/conversations/message_summary{,_loader,_query}.rb`,
`app/jobs/migration/backfill_conversation_last_message_at_job.rb`, and
`config/initializers/active_storage.rb`.

## What upstream ships in 4.20.x

**Platform (the risky part)**

- Rails 8.0.5.2, Ruby 3.4.13, `sprockets-rails`, `ruby-vips` ≥ 2.2.1,
  administrate 1.0.0 + `administrate-field-active_storage` 1.0.6.
  `administrate-field-belongs_to_search`, `listen` and `pry-rails` are gone.
- `audited` 5.8, `rails-i18n` 8.0.2, `hairtrigger` 1.3.1, `ai-agents` 0.14,
  `ruby_llm` 2.1.1, `groupdate` ≥ 6.8.0.
- `config/secrets.yml` deleted; `config.active_support.message_serializer =
  :json` and `to_time_preserves_timezone = :zone`; `Rack::Deflater` before
  `Rack::ETag`.
- All `enum` declarations moved to the Rails 8 `enum :name, {...}` form.
- ActiveStorage now blocks libvips loaders for bmp/ico/psd and ships a legacy
  Marshal reader for old signed blobs (`ActiveStorageLegacyMessageReader`).

**Dashboard i18n**

- Every `app/javascript/dashboard/i18n/locale/<lang>/index.js` is deleted.
  One loader (`i18n/index.js`) eagerly globs `./locale/<lang>/*.json`, so any
  JSON file dropped in a locale directory is picked up automatically. The
  fork's `appleMessages.json` needs no wiring.

**Frontend / product**

- Command bar v2 (`@chatwoot/jumpbar`, `command_bar_v2` UI setting), natural
  date parsing via `@chatwoot/natural-date` (the local `snoozeDateParser/` is
  deleted), `papaparse`, Captain avatar package.
- Data exports and a rewritten CSV data-import pipeline, Captain MCP
  servers/tools, Instagram unified login, Shopify custom app + storefront
  widget, Bandwidth SMS OAuth/callback auth, CSAT response window, voice call
  routing/announcements and WhatsApp call hours, contact identity verifier,
  Companies domain normalisation, work preferences.
- Conversation `last_message_at` + `Conversations::MessageSummary*`, email
  quoted-thread handling, `messages#create` rejects unknown message types.
- Removed: classic copilot (enterprise components/jobs/services), call business
  hours pages, WhatsApp access requests, super-admin `push_diagnostics` route,
  `Facebook::Messenger::Server` mount (now
  `Integrations::Facebook::WebhookServer`).

## Learnings applied

Sources: `docs/sync/phase-7-summary.md`, `docs/sync/v4.19.1/UPGRADE_PLAN.md`
(execution log), `docs/apple-messages/AMB_DEPENDENCY_MAP.md`.

1. **The phase approach still works**, but insert a **Rails 8 boot gate** after
   Phase 2 + 3: `bundle exec rails runner 'puts Rails.version'`,
   `zeitwerk:check`, and a request to `/` before touching any conflict file.
2. **Upstream removes AMB code from shared files.** For AMB-heavy files prefer
   *keep ours, then port the upstream change*, not the reverse (ReplyBox,
   ConfigurationPage, Settings, Message).
3. **The guard script is the regression net.** Run `script/check_amb_sync.sh`
   after every phase; it now also covers the v4.20.3 layout changes.
4. **Route collision**: upstream owns `templates` (settings route); the fork's
   page stays `apple-message-templates` (`apple_message_templates_list`). Keep
   both in `settings.routes.js`.
5. **pnpm overrides**: `package.json` `pnpm.overrides` are still ignored by
   pnpm v10; verify the resolved Vite version after `pnpm install` instead of
   trusting the manifest.
6. **Don't resurrect `en/index.js`.** Resolve the upstream deletion by accepting
   it. `appleMessages.json` is globbed by the new loader.
7. **Don't hand-roll an ActiveStorage message-verifier shim.** Upstream's Rails 8
   commit already rotates the serializer for legacy Marshal blobs; the fork's
   `config/initializers/active_storage.rb` is untouched and should stay that way.
8. **AMB uses MiniMagick/ImageProcessing, not libvips**, for the PNG encoder and
   rich-link images. The `ruby-vips`/`VIPS_BLOCK_UNTRUSTED` additions affect
   ActiveStorage variants only, but re-test the 200 KB PNG ladder in the rebuilt
   Alpine 3.23 image (ImageMagick version changes).

## Pre-flight (before creating the sync branch)

Working tree on `sync/v4.19.1` is **dirty with deliberate local changes**:

- `.mcp.json` (`alwaysLoad` for the MCP server) — local tooling config, not part
  of the sync.
- `certs/apple_pay/apple-developer-merchantid-domain-association.txt`,
  `public/.well-known/apple-developer-merchantid-domain-association`,
  `public/.well-known/msp.rhaps.net/...txt` — rotated Apple Pay domain
  association files (production-facing).

Commit or stash them so the merge starts clean, and keep them out of the sync
commits. Then `git switch -c sync/v4.20.3` from the clean `sync/v4.19.1`.

Runtime pins:

- Ruby: fork 3.4.12, upstream 3.4.13. Bump to **3.4.13** with the Rails 8
  upgrade (`RUBY_CONFIGURE_OPTS="--with-openssl-dir=$(brew --prefix openssl@3)"`
  on this Mac). Update `.ruby-version`, `Gemfile`, both Dockerfiles, CircleCI,
  devcontainer.
- Node: both 24.22.3 — no action.
- Database: take a production dump before migrations
  (`docs/sync/prod-sync-guide.md`). Production is the Synology NAS.

## Phases

### Phase 0+1 — bulk non-conflicting upstream files

Check out the 2,361 files in `upstream_only_files.txt` from `v4.20.3`, then apply
`upstream_deletions_renames.txt`. What needs care:

- **i18n `index.js` deletions** (all locales) → Phase 4. Do not restore the
  fork's `en/index.js`.
- **`helper/snoozeDateParser/` deleted** → replaced by `@chatwoot/natural-date`.
  No fork file imports it; `snoozeHelpers.js` is upstream-owned and updated in
  the same checkout.
- **`app/views/fields/belongs_to_search/*` and
  `app/assets/stylesheets/administrate/application.scss` deleted** → administrate
  1.0 + sprockets-rails. The fork's dashboards use `Field::ActiveStorage`,
  `Field::HasMany`, `Field::Number`, not `BelongsToSearch`; verify the Super
  Admin still renders after Phase 2.
- **`config/secrets.yml` deleted.** The fork's
  `config/initializers/00_suppress_secrets_deprecation.rb` exists only to work
  around it; remove the shim in Phase 7 and boot-check with and without
  `SECRET_KEY_BASE`.
- **Classic copilot deletions** (enterprise components/jobs/services) are matched
  by upstream updates to every importer; the fork does not import them
  (verified).
- `lib/custom_markdown_renderer.rb` → `lib/portal_article_markdown_renderer.rb`;
  the fork has no reference to the old constant.
- `Facebook::Messenger::Server` mount → `Integrations::Facebook::WebhookServer`.
- Upstream's `app/controllers/apple_app_controller.rb` is the iOS app-site
  association endpoint (`.well-known/apple-app-site-association`), not AMB.
  Keep it; it does not collide with the fork's `apple_messages_*` controllers.
- New upstream directories arrive wholesale (`data_exports`, `data_imports/csv`,
  `captain/mcp*`, `instagram/unified*`, `shopify/*`, `conversations/message_summary*`,
  `models/concerns/conversation_message_activity.rb`).

Commit this phase alone and run `script/check_amb_sync.sh`.

### Phase 2 — Gemfile / package.json / lockfiles / runtime

Take upstream's manifests, then re-apply the fork delta
(`git diff v4.19.1 HEAD -- Gemfile package.json`):

- **Gemfile**: keep fork gems `fiddle`, `passbook2` (Apple Wallet), and
  `parallel_tests`. Drop `administrate-field-belongs_to_search` (upstream), keep
  `image_processing` (AMB needs MiniMagick). Take Rails 8, `sprockets-rails`,
  `ruby-vips`, administrate 1.0.0.
- `bundle install` with Ruby 3.4.13; regenerate `Gemfile.lock`.
- **package.json**: take upstream (`@chatwoot/jumpbar`, `@chatwoot/natural-date`,
  `papaparse`, `@chatwoot/captain-avatar`, removed `sync:i18n` script and
  `bin/sync_i18n_file_change`), re-apply the fork security bumps and overrides
  (`dompurify` 3.4.17, `js-cookie`, `markdown-it`, `vue` 3.5.42, `vite` 6.4.5,
  rollup/minimatch/… overrides) and decide the fate of the unused `posthog-js` /
  `vue-virtual-scroller` entries (previous sync left them; neither is imported
  by any frontend file today).
- `pnpm install`; check `pnpm why vite` / resolved version.
- **docker/Dockerfile**: adopt upstream's `node-modules` stage and Alpine 3.23,
  keep Node 24.22.3, and confirm the final image still installs `imagemagick`
  (AMB PNG/rich-link encoding) — upstream keeps it, the fork's deploy overrides
  (`Dockerfile.production*`) also list it.
- Boot gate #1: `bundle exec rails runner 'puts Rails.version'`,
  `bin/rails zeitwerk:check`, `pnpm exec vite build`. Fix load errors before
  continuing.

### Phase 3 — `db/schema.rb` + migrations

24 new migrations. Merge `schema.rb` keeping fork-only tables/columns (AMB
tables, attachments encryption columns, message templates, shared Apple images)
and the fork's **pgvector-free schema** (no `enable_extension "vector"`).
Upstream's `schema.rb` still starts with `ActiveRecord::Schema[7.1]` because the
release branch was not re-dumped after the Rails 8 upgrade; our local
`db:migrate` will rewrite it to `ActiveRecord::Schema[8.0]`. Keep that — it is
not drift.

Data/side-effect migrations to read before production:

| Migration | Effect |
|---|---|
| `20261103142055_enable_data_import_for_all_accounts` | bulk-updates every account's feature flag; empty `down` |
| `20261104104833_add_callback_auth_to_channel_sms` | adds `channel_sms.secret`, backfills one per channel, flips the default |
| `20261111031108_replace_retired_gpt_five_captain_models` | runs `Migration::ReplaceRetiredCaptainModelsJob.perform_now` inside the migration |
| `20261118005459_enqueue_move_whatsapp_call_recordings_to_calls_job` | enterprise only; enqueues a job one hour out |
| `20261119073144_store_captain_response_embeddings_in_row` | `SET STORAGE PLAIN` on `captain_assistant_responses.embedding` + drops an ivfflat index; works on the fork's `text` column, `down` needs pgvector |
| `20261123065557_remove_old_copilot_model_settings` | runs `Migration::RemoveOldCopilotModelSettingsJob.perform_now` |
| `20261124153923_normalize_company_domains` | lowercases existing company domains; empty `down` |

Other notes:

- `20261124175230_add_last_message_at_to_conversations` adds the column, but
  **nothing enqueues `Migration::BackfillConversationLastMessageAtJob`**. Run it
  per account after deploy, otherwise existing conversations sort with a null
  `last_message_at`.
- Several migrations use `algorithm: :concurrently`; run them outside a
  transaction (the files already `disable_ddl_transaction!`).
- Run `bin/rails db:migrate` on a **clone of the production dump**, not an empty
  DB, then `git checkout -- app enterprise` to drop the annotation rewrite.
- `db:migrate` may rewrite model annotations; revert before committing.

### Phase 4 — i18n

- Accept the deletion of **every** `locale/*/index.js`, including the fork's
  `locale/en/index.js` (it imports `appleMessages.json`). The new
  `i18n/index.js` globs `./locale/en/*.json`, so `appleMessages.json` keeps
  working untouched.
- Verify the new loader's locale list matches `config/initializers/languages.rb`
  exactly (43 locales; upstream adds `hr`). The extra deleted `index.js` files
  belong to locales that are no longer enabled (`hi`, `ka`, `ms`, `ne`, `ur`,
  `zh`, …), so their JSON is not loaded either.
- Merge `config/locales/en.yml` key-level (upstream +136/−11 lines, 25 hunks):
  keep `SIDEBAR.APPLE_TEMPLATES`, `TEMPLATES.BUILDER.PARAMETERS`, AMB inbox
  strings, and the error keys used by `Api::V1::InboxesHelper`.
- Merge the en JSON files key-level, in upstream key order: `contact.json`,
  `conversation.json`, `inboxMgmt.json`, `settings.json`, `integrations.json`.
  Other languages stay Crowdin-owned.

### Phase 5 — Ruby conflict zone (AMB-hot first)

| File | Upstream change | AMB risk |
|---|---|---|
| `app/models/message.rb` | Rails 8 `enum :message_type/content_type/status`, `BOT_SENDER_TYPES`, `before_commit :set_conversation_activity`, `record_message_activity!`, `last_message_at`, `message_summary`, email quote helpers, `widget_push_event_data` | Keep the 10 AMB `content_type` values, `normalize_sender_type`, `ensure_content_type`, `@skip_send_reply_job`, `external_source_id_apple_messages`. **Convert the fork's `enum content_type:`/`enum status:` to the Rails 8 form or the app will not boot.** `set_conversation_activity` left the `after_create_commit` list — AMB's `skip_send_reply_job` path creates the message then attaches files, so confirm `last_activity_at`/`last_message_at` still update exactly once. |
| `app/builders/messages/message_builder.rb` | `message_type.to_s`, unknown-type validation | Keep the `skip_send_reply_job` ivar, the Apple `content_attributes[:images]`, `external_created_at`, and `content_type: params[:content_type] || 'text'`. The new validation runs before `sender`, so AMB's `apple_*` content types are unaffected. |
| `app/models/conversation.rb` | `ConversationMessageActivity`, `message_summary`, `clear_invalid_ai_assignee`, `last_message_at` | AMB bot flows create/close conversations; `record_message_activity!` writes `last_message_at` and `last_activity_at` in one update. Re-test bot reopen/close and interactive responses. |
| `app/models/attachment.rb` | Rails 8 `enum :file_type`, `file_blob_within_account` validation (`AccountBlobFinder`) | Keep AMB's USDZ content types and encryption columns/methods. The new validation only fires when attaching by signed-ID String; verify AMB ingest (`incoming_message_service`, `bot_message_sender`, list/time picker images) still attaches blobs owned by the account and does not hit `:invalid`. |
| `app/models/inbox.rb` | `InboxCsat` concern, portal validation | AMB inbox creation/update must keep `channel_type`/`channel` attrs; CSAT window now lives on the inbox. |
| `app/controllers/api/v1/accounts/conversations/messages_controller.rb` | translation error handling | Keep the AMB `create_params` allowlist applied only on the Apple branch, and the retry semantics that must not clear `source_id` for AMB. |
| `app/controllers/api/v1/accounts/inboxes_controller.rb` + `app/helpers/api/v1/inboxes_helper.rb` | Bandwidth include/`before_action`, update order, CSAT window params, SMTP/IMAP hardening | Keep AMB channel params/attrs and `_inbox` fields. `update_channel` now runs before `update_inbox_working_hours`; confirm AMB channel save still validates. |
| `app/views/api/v1/models/_inbox.json.jbuilder` | Bandwidth provider config, voice/call routing partials | Keep the fork's Apple attributes block. |
| `config/routes.rb` | data exports, MCP, Instagram, Shopify, call announcements/routing, `devise_for` skips, `app` scope | Keep AMB webhook/attachments/landing/payment routes, `apple-message-templates`, and shared Apple images. Do not let upstream's `templates` replace the Apple route. |
| `db/schema.rb`, `config/locales/en.yml`, `Gemfile`, `Gemfile.lock`, `package.json`, `pnpm-lock.yaml`, `.env.example` | see Phases 2–4 | keep fork keys/envs |
| `config/initializers/rack_attack.rb`, `filter_parameter_logging.rb`, `config/environments/development.rb` | new throttles, params filter, removed dev settings | take upstream, re-apply the fork delta; `ruby -c` each file |
| `enterprise/app/models/enterprise/concerns/attachment.rb` | audio-transcription double-enqueue guard | no AMB surface, take upstream |
| `.circleci/config.yml`, `.devcontainer/*`, `docker/Dockerfile`, `deployment/setup_20.04.sh` | Ruby 3.4.13 / Alpine 3.23 / Node stage | keep fork 24.22.3 pin and certs/deploy steps |

The 37 non-AMB conflict files (`conflict_non_amb_files.txt`: `account.rb`,
`company.rb`, `channel/instagram.rb`, `channel/whatsapp.rb`, `campaign.rb`,
`category.rb`, `platform_banner.rb`, `integrations/app.rb`, `inbox_policy.rb`,
`redis_keys.rb`, captain models, `campaign_recipient.rb`, …) follow the same
rule: **take upstream, then re-add the fork delta** shown by
`git diff v4.19.1 HEAD -- <file>`. Inspect each delta; the v4.19.1 sync found
stale fork drift this way.

**Rails 8 checklist** while resolving this phase:

- Convert every fork `enum x: {...}` to `enum :x, {...}` (message, attachment,
  AMB channel models, campaign/category if the fork touched them).
- Decide the `00_suppress_secrets_deprecation.rb` shim: upstream deleted
  `config/secrets.yml`, so remove the shim and boot with/without
  `SECRET_KEY_BASE`.
- Do not override `config.active_support.message_serializer` or the
  ActiveStorage verifier rotation — upstream's defaults preserve old signed
  blob URLs.
- Keep `config/application.rb` `load_defaults 7.0` (upstream did not move to
  8.0); merge the fork's existing settings underneath upstream's additions.
- Administrate 1.0: check `app/dashboards/*` (`Field::ActiveStorage` options,
  `Field::Number.with_options(searchable:)`) and the Super Admin pages after
  boot. The fork's custom admin styling used `_variables.scss` /
  `application.scss`; upstream deleted the latter, so re-validate the Super
  Admin look.
- `config/initializers/active_job_log_sanitizer.rb` monkeypatches `Rails.logger`;
  it is not AMB but is fragile across Rails 8's logger changes — verify logs in
  dev and keep it only if it still works.

### Phase 6 — frontend conflict zone (build after each sub-phase)

**6a — Navigation.** `Sidebar.vue` (+60/−18): upstream adds command-bar v2
(`@chatwoot/jumpbar`, `useUISettings.command_bar_v2`), renames the Captain tools
entry, makes the Data entry unconditional, and adds a Settings Copilot entry.
Keep the fork's Apple Templates entry (`apple_message_templates_list`) and its
icon. Re-run the guard after the merge.

**6b — Inbox settings.** `Settings.vue` (+94): `SettingIntroBanner` now takes
`#meta`/`#actions` slots, adds Bandwidth reconnection and calling helpers.
`ConfigurationPage.vue` (+65) is upstream-only additions (Bandwidth voice).
`Index.vue` (+13), `ChannelItem.vue` (+16). Keep the AMB configuration tab
(`isAnAppleMessagesForBusinessChannel`) and the fork's 1,027-line
`ConfigurationPage.vue` delta; port upstream's new imports/props only where AMB
does not already cover them.

**6c — ReplyBox.** `ReplyBox.vue` (+58/−13) is small upstream and the fork's
delta is ~1,210 lines: keep the fork file and port the hunks — copilot accepted
message becomes `{content, action}`, `email_quote_appended` for email channels,
`INSERT_INTO_RICH_EDITOR` while copilot is active, optional-chained ninja-keys.
`useFileUpload.js` (+3): direct upload only when a conversation exists — this
can change AMB attachment staging; re-test template attachments and USDZ.
`ReplyBottomPanel.vue` is not touched upstream this time; leave the fork's
`AppleMessagesButton`/USDZ support alone.

**6d — Messages.** `components-next/message/constants.js` (+1: voice-call end
reason). `Message.vue` is **not** changed upstream; the 11 Apple bubbles and their
routing stay as-is. Upstream-only bubble changes (`Image.vue`, `Video.vue`,
`VoiceCall.vue`) arrive via Phase 0+1.

**6e — Routes/store.** `settings.routes.js` (+2: copilot route) — keep both
`appleMessageTemplates` and upstream's `templates`. `store/mutation-types.js`
(+1). `ContactNotes.vue`, `InboxItemHeader.vue` are trivial.

**6f — i18n JSON.** See Phase 4. The `en` JSON key-level merge is where AMB UI
strings live (`appleMessages.json` is separate and untouched).

### Phase 7 — leftovers, Rails 8 cleanup, dangling imports

- Delete `config/initializers/00_suppress_secrets_deprecation.rb` (or prove it
  is still needed). Leave the fork gems (`fiddle`, `passbook2` for Apple Wallet,
  `parallel_tests`) in place.
- `pnpm exec vite build` (catches dead imports such as the deleted snooze parser
  and copilot components), `pnpm eslint`, `bundle exec rubocop`.
- `bundle exec rails zeitwerk:check` and a Super Admin smoke request
  (administrate 1.0).
- Grep for imports of deleted files:
  `WhatsappAccessRequestDialog`, `CallBusinessHoursSettings`,
  `CallRecordingSettings`, `snoozeDateParser`, `CopilotThinkingBlock`,
  `ToggleCopilotAssistant`, `belongs_to_search`.
- Update `script/check_amb_sync.sh` only if a new AMB invariant appears; it
  already includes the v4.20.3 layout checks.

## Verification gate (after every phase from 2 onward)

```bash
./script/check_amb_sync.sh                     # AMB invariants
bundle exec rails zeitwerk:check
pnpm exec vite build && pnpm test
bundle exec rspec spec/services/apple_messages_for_business \
  spec/jobs/apple_messages_for_business \
  spec/models/channel spec/controllers/api/v1/accounts/conversations
bundle exec rails runner script/test_amb_bot.rb -- INBOX_ID CONVERSATION_ID --dry-run   # all bot payloads
```

Manual (dev server `./script/dev-server.sh start`):

- `/` in an AMB conversation → list_picker sends the rich Apple payload, not
  plain text; a USDZ-only template arrives on the device; a >200 KB rich-link
  image is still re-encoded to PNG under the limit.
- Settings → Apple Templates visible; Settings → Inboxes → AMB inbox shows
  "Apple Messages for Business" and the Configuration tab.
- Conversation sidebar shows Apple capabilities; AMB auth/payment modals keep the
  blue border in light and dark.
- Bot flows: opt-out, interactive response (quick reply/list picker/time picker),
  conversation close/reopen, auth and Apple Pay.
- Super Admin renders (administrate 1.0) and the fork's admin styling survives.
- Non-AMB regression: web widget/email send, a CSV data import (new pipeline),
  command bar v2 toggle, snooze parsing (now `@chatwoot/natural-date`).
- i18n: dashboard loads in a non-English locale; Apple Templates page strings
  still resolve.

## Rollback / deploy

Production is the Synology NAS (`docker-compose.nas.yml`, see
`docs/sync/prod-sync-guide.md`). Take a DB dump before running the 24
migrations; several are not reversible (feature-flag bulk update, company domain
normalisation, removed copilot settings). Keep the `sync/v4.19.1` image tag for
rollback. Rails 8 needs a **new base image** (Ruby 3.4.13, Alpine 3.23), so the
rollback path is "redeploy the previous image tag", not "flip a gem version".

## Open questions

- Ruby **3.4.13** (match upstream/Rails 8) vs staying on 3.4.12? Recommendation:
  bump to 3.4.13.
- `config.load_defaults`: upstream stays on 7.0 despite Rails 8. Follow upstream
  for this sync and revisit new-framework defaults separately.
- Keep the unused `posthog-js` / `vue-virtual-scroller` frontend entries or drop
  them now? Previous sync left them; dropping is a one-line cleanup if nothing
  imports them.
- Is `pgvector` available in production? The new storage migration works on the
  fork's `text` column, but `down` and future embedding features assume it.
- The classic-copilot removal is upstream-wide; confirm the fork does not use
  `Captain::Copilot::*` or the deleted copilot components outside AMB.

## Appendix — how the inventories were generated

```bash
BASE=v4.19.1; TARGET=v4.20.3; D=docs/sync/v4.20.3

git diff --name-status "$BASE" "$TARGET" > "$D/upstream_diff_namestatus_${BASE}_to_${TARGET}.txt"
git diff --name-only   "$BASE" "$TARGET" | sort > "$D/upstream_changed_files.txt"

# files touched by both upstream (BASE→TARGET) and the fork (BASE→HEAD)
comm -12 <(git diff --name-only "$BASE" "$TARGET" | sort) \
         <(git diff --name-only "$BASE" HEAD | sort) > "$D/conflict_files.txt"

# upstream files the fork never touched
comm -23 <(git diff --name-only "$BASE" "$TARGET" | sort) \
         <(git diff --name-only "$BASE" HEAD | sort) > "$D/upstream_only_files.txt"

git diff --name-status --diff-filter=DR "$BASE" "$TARGET" > "$D/upstream_deletions_renames.txt"
git diff --name-status --diff-filter=A  "$BASE" "$TARGET" -- db/migrate \
  | cut -f2 | sort > "$D/new_migrations.txt"
```

`amb_hot_files.txt` is the subset of `conflict_files.txt` whose working-tree
content matches `apple|Apple|AMB` (32 files), plus the 7 upstream-only files
listed at the top of this document. `conflict_non_amb_files.txt` is
`conflict_files.txt` minus the non-curated subset (37 files).
