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
> The fork's `docs/reference/rails-upgrades/assessment.md` is the source for the
> Rails 8.0 risk list; this sync is its **Rails 8.0.5.2 checkpoint**, not the
> future Rails 8.1 target.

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
4. **Route collision**: upstream owns `templates` (settings route, name
   `settings_templates`); the fork's page stays `apple-message-templates`
   (`apple_message_templates_list`). Keep both imports in `settings.routes.js`.
   The fork's `settings/templates/template.routes.js` has been dead since
   `148d603281` and reuses upstream's path — never wire it.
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
9. **Template wiring was the v4.12→v4.13 blind spot** (`phase-7-summary.md`):
   the routes import, the sidebar entry and the store registration were each
   missed once. The Phase 6g audit and the guard now cover the whole
   unified-template stack.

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

The AMB test scripts under `script/` are gitignored by `.gitignore:149`
(`script/*`; only deploy scripts, the docs-link files and the tracked
`check_amb_sync.sh` are excepted). `test_amb_bot.rb`,
`test_construct_payload_maps.rb`, `test_image_fetch_service.rb`,
`check_last_timepicker_payload.rb` and `check_time_picker_image.rb` therefore
exist only in this working copy: they survive `git switch` but not
`git clean -xfd` or a fresh clone. Back them up, or
`git add -f script/test_amb_bot.rb` if the verification gate must be reproducible.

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
- `script/rails_upgrade/preflight.rb` is replaced by upstream's 4.20.3 version,
  which adds `check_rails_8_compatibility` (administrate 1.0, groupdate,
  rails-i18n, the `app` route shape, `to_time_preserves_timezone`). It is part
  of the verification gate.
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
- **Dockerfiles**: adopt upstream's `node-modules` stage and Alpine 3.23 in
  `docker/Dockerfile`. In the fork-owned `Dockerfile.production` and
  `Dockerfile.production.lightweight`, bump `ruby:3.4.12-slim` → `3.4.13-slim`,
  keep Node 24.22.3, and add `ENV VIPS_BLOCK_UNTRUSTED=1` (Rails 8.0.5.1+
  requires the untrusted-loader block; upstream's Dockerfile already sets it).
  Both production images must keep `imagemagick` (AMB PNG/rich-link encoding) and
  `libvips42` (`ruby-vips`). Bundler `2.5.16` still matches `Gemfile.lock` after
  the Rails 8 bump — keep that pin.
- **Rails 8 boot floor (before the first boot):** apply the keyword-enum
  conversion to the 12 conflict models listed in Phase 5 and take upstream's
  `scope path: 'app'` route shape. Rails 8 removes the keyword `enum` form, so
  the app cannot boot before this; the edits are mechanical and Phase 5 still
  re-applies the rest of upstream's hunks.
- Boot gate #1: `bundle exec rails runner 'puts Rails.version'`,
  `bin/rails zeitwerk:check`, `pnpm exec vite build`. Fix load errors before
  continuing.

### Phase 3 — `db/schema.rb` + migrations

24 new migrations. Merge `schema.rb` keeping fork-only tables/columns: the AMB
tables, the attachment encryption columns, and the whole unified-template stack
(`message_templates`, `template_content_blocks`, `template_channel_mappings`,
`template_usage_logs`) plus `apple_list_picker_images` and `shared_apple_images`,
including their indexes and foreign keys. Keep the fork's **pgvector-free
schema** (no `enable_extension "vector"`). The fork's template migrations
(`20251010…`, `20251107…`, `20260314…`) are older than the 4.20.3 set and
already applied; there is no timestamp collision with the 24 new files.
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
  keep `SIDEBAR.APPLE_TEMPLATES`, AMB inbox strings, and the `errors.inboxes.*`
  keys used by `Api::V1::InboxesHelper`. (Apple-template builder strings are
  not in `en.yml`.)
- Template UI strings live in two fork-owned files that upstream did **not**
  change in 4.20.3: `en/templates.json` (`TEMPLATES.BUILDER.*`,
  `TEMPLATES.SELECTOR.*`) and `en/appleMessages.json`
  (`APPLE_MESSAGES.TEMPLATES.*`). They are not in the merge list and must not be
  overwritten by a bulk checkout.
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
| `config/routes.rb` | data exports, MCP, Instagram, Shopify, call announcements/routing, `devise_for` skips, `app` scope | Keep the AMB webhook/attachments/landing/payment routes, the account-level `resources :templates` block (`render_template`, `attach_files`, `remove_attachment`, `reorder_attachments`, `validate_images`, `from_apple_message`), `bot_templates` (search/render/send), `shared_apple_images`, `apple_amb_images` (copy_from/bulk_upload), `apple_construct_payload`, `apple-message-templates`, and shared Apple images. Upstream's routes are additive; do not let upstream's frontend `templates` page replace the Apple one. |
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

- Keyword enums: all 32 files are upstream-changed, so Phase 0+1 fixes the 20
  upstream-only ones. The 12 conflict models — `message.rb`, `attachment.rb`,
  `conversation.rb`, `inbox.rb`, `campaign.rb`, `agent_bot.rb`,
  `agent_bot_inbox.rb`, `campaign_recipient.rb`, and
  `captain/{assistant_response,document,faq_observation,faq_suggestion}.rb` — are
  converted in Phase 2's boot floor; keep them in `enum :x, {...}` form while
  re-applying upstream's hunks. `check_amb_sync.sh` fails on any remaining
  keyword enum once the lockfile is on Rails 8.
- `config/initializers/monkey_patches/schema_dumper.rb` is unchanged upstream but
  is the known fragile point in `docs/reference/rails-upgrades/assessment.md`:
  run `bin/rails db:schema:dump` and confirm extensions, triggers, indexes and the
  fork tables survive.
- Rails 8.0 removes the singular `resource :app` form used by mailers. The merged
  `config/routes.rb` must use upstream's `scope path: 'app', as: 'app'` (the
  upstream preflight asserts `app_account_path(1) == '/app/accounts/1'`) and keep
  `config.active_support.to_time_preserves_timezone = :zone`.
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

**6e — Routes/store.** `settings.routes.js` (+2: copilot route) — keep the
upstream `templates/templates.routes` import (route `settings_templates`) and the
fork's `appleMessageTemplates` import (routes `apple_message_templates_*`). The
fork also carries `settings/templates/template.routes.js` (route
`templates_list`, same URL path as upstream); it has been dead since
`148d603281` — delete it or leave it unwired, never add it to
`settings.routes.js`. `store/mutation-types.js` (+1). `ContactNotes.vue`,
`InboxItemHeader.vue` are trivial.

**6f — i18n JSON.** See Phase 4. The `en` JSON key-level merge is where AMB UI
strings live (`appleMessages.json` is separate and untouched).

### Phase 6g — Template subsystem audit (views, modals, template messages)

**Verdict:** no fork template file is in `conflict_files.txt`. Upstream 4.20.3
does not rewrite the template system; the only template-adjacent upstream
**backend** changes are `MessageTemplates::HookExecutionService` (+2 conditions
that exclude missed-call messages) and `hr`/`zh_CN` translation files. The shared
UI changes (`Dialog.vue`, `useFileUpload.js`) are covered below. The risk is
preservation and integration, not conflict resolution.

The fork's stack (all fork-only or upstream-untouched, so Phase 0+1 leaves it
alone):

| Layer | Files |
|---|---|
| Data | `message_templates`, `template_content_blocks`, `template_channel_mappings`, `template_usage_logs`, `apple_list_picker_images`, `shared_apple_images`; migrations `20251010065533_create_unified_template_system`, `20251010215900_add_metadata_to_message_templates`, `20251107141219_add_attachment_metadata_to_message_templates`, `20260314000001_add_index_message_templates_account_created_at` |
| Models | `app/models/message_template.rb`, `template_content_block.rb`, `template_channel_mapping.rb`, `template_usage_log.rb`, `apple_list_picker_image.rb`, `shared_apple_image.rb`, `app/policies/message_template_policy.rb` |
| API | `templates_controller` (CRUD, `render_template`, `attach_files`, `remove_attachment`, `reorder_attachments`, `validate_images`, `from_apple_message`), `bot_templates_controller` (search/render/send), `shared_apple_images_controller`, `inboxes/apple_amb_images_controller` (copy_from/bulk_upload), `inboxes/apple_construct_payload_controller` |
| Services | `app/services/templates/**` (adapters, bot renderer/messaging, migration services), `apple_messages_for_business/template_facade.rb`, `template_migrator.rb`, the `send_*` services, `png_encoder_service.rb`, `image_fetch_service.rb`, `lib/tasks/templates_migration.rake` |
| Settings views | `routes/dashboard/settings/apple-message-templates/` — `Index.vue`, `TemplateBuilder.vue`, `ParameterEditor`, `ContentBlockList`/`ContentBlockEditor`, `TemplatePreview`, `AttachmentManager`, `ImageValidationModal`, `SharedImageSelector`, and the 8 block editors (text, media, button_group, list_picker, time_picker, quick_reply, payment, form) |
| Composer / modals | `AppleMessagesComposer.vue`, `TemplateSelector.vue`, `AppleMessagesButton.vue`, `components-next/message/modals/` (`AppleAuthModal`, `AppleFormBuilder`, `ApplePayloadModal`, `ApplePaymentModal`, `EnhancedTimePickerModal`, `SaveAsTemplateModal`), `components-next/message/components/SharedImageSelector*` |
| Campaigns | `AppleMessagesCampaignDialog/Form`, `InvitationTemplatePicker`, `AppleMessagesCampaignEmptyState`, `AppleMessagesCampaignsPage` |
| Store / API | `store/modules/messageTemplates.js` (registered in `store/index.js`), `api/templates.js`, the `apple*Images`/`sharedAppleImages` API clients, `useSharedAppleImages` |
| i18n | `en/templates.json` (`TEMPLATES.BUILDER.*`, `TEMPLATES.SELECTOR.*`), `en/appleMessages.json` (`APPLE_MESSAGES.TEMPLATES.*`) |

Merge actions:

1. **Schema (Phase 3):** keep the six tables and their indexes/FKs exactly as in
   the fork's schema; the 24 upstream migrations never reference them.
2. **Routes (Phase 5):** keep the account-level template block verbatim (see the
   Phase 5 table). Upstream's `templates` settings page is frontend-only and does
   not add an account-level `TemplatesController`.
3. **Settings wiring (Phase 6e):** upstream `templates/templates.routes`
   (`settings_templates`) and fork `apple-message-templates` routes
   (`apple_message_templates_list/new/edit`) must both be imported; the old
   singular `settings/templates/template.routes.js` stays dead.
4. **Sidebar (Phase 6a):** keep both `Settings Templates` and
   `Settings Apple Message Templates` entries.
5. **i18n (Phase 4):** do not overwrite `templates.json`/`appleMessages.json`;
   the new loader globs the latter automatically.
6. **Attachments:** builder uploads go through `TemplatesAPI.uploadAttachment`
   (not `useFileUpload`), so upstream's direct-upload change does not affect
   them. Template attachments are copied into messages with `io:` and are
   unaffected by `Attachment#file_blob_within_account`; the wallet-pass path
   attaches an **unattached** signed-ID blob, which `AccountBlobFinder` allows.
   Keep the USDZ types in `Attachment::ACCEPTABLE_FILE_TYPES`.
7. **Dialogs:** upstream's `Dialog.vue` change is additive (`disableClose`,
   cancel handling); the Apple modals either use the legacy
   `dashboard/components/Modal.vue` or define their own markup. Re-test modal
   close/backdrop behavior only.
8. **Rails 8:** the template models use no `enum`/serializer APIs removed by
   Rails 8; only the shared `Message`/`Attachment` changes apply.

Template verification matrix (add to the gate below):

- Settings → Apple Templates: list, filter by category/status/channel, search,
  pagination; create/edit/delete; `validate_images` reports missing identifiers
  per AMB inbox and copies from another inbox.
- Builder: all 8 UI block types, parameter editor, preview render; attachments
  (upload/delete/reorder, max 5/100 MB, USDZ accepted and delivered).
- Shared images: system/branding/template lists, upload/delete, shared override.
- Composer `/`: selector opens; search filters; Enter does not send and `/` does
  not leak into ProseMirror while it is open; send one message of each type
  (list picker, time picker, quick reply, form, form response, custom payload,
  rich link, authentication, Apple Pay/payment, custom app, invitation).
- Save-as-template: round-trip from a sent message (`from_apple_message`) and
  resend the saved template.
- Campaign: create an Apple invitation campaign with `InvitationTemplatePicker`
  and send it.
- Bot API: `GET /bot_templates/search`, `POST /bot_templates/render`,
  `POST /bot_templates/send_message` with both `X-Api-Access-Token` and
  `?api_access_token=`; usage is logged in `template_usage_logs`.
- Data: `bundle exec rake templates:validate` and a dry-run migration
  (`templates:migrate:all` on a dev clone) keep the template tables consistent.

Documentation review (`docs/apple-messages/`, `docs/templates/`,
`docs/reference/api/`):

- Use as the functional reference: `docs/templates/MESSAGETEMPLATE_ARCHITECTURE.md`,
  `MESSAGETEMPLATE_API_REFERENCE.md`, `docs/reference/api/template-schema-reference.md`,
  `bot-templates-api.md`, `docs/apple-messages/guides/APPLE_MESSAGES_TEMPLATE_CREATION.md`,
  `TEMPLATE_IMAGE_VALIDATION_IMPLEMENTATION.md`,
  `SHARED_IMAGE_SELECTOR_COMPONENT.md`, `AMB_BOT_SMOKE_TEST.md`,
  `ACOUSTIC_HOUSE_BOT_TEMPLATE_SYNC.md`.
- Known drift to account for (treat routes/code as source of truth, fix after the
  merge): five AMB docs still point at `settings/templates/…` although the page
  moved to `settings/apple-message-templates/` in `148d603281`;
  `TEMPLATE_IMAGE_VALIDATION_IMPLEMENTATION.md` documents
  `apple_list_picker_images/copy_from|bulk_upload` while the live route is
  `apple_amb_images`; `docs/templates/unified-template-system-architecture.md`
  lists `/messages/from_template`, which has no route (the send path is
  `bot_templates#send_message`); implementation headers still say Ruby 3.3 /
  Rails 7.1.
- Earlier sync inventories (`docs/sync/v4.17.0/amb_only_files.txt`) also list
  the pre-rename `settings/templates/…` paths; map them to
  `settings/apple-message-templates/…` when diffing against the fork.
- Pre-existing dead code, not upgrade blockers: `TemplatesAPI.sendMessage` and
  `TemplatesAPI.testTemplate` have no route/controller; the composer path passes
  `search` while `TemplatesAPI.get` reads `searchKey` (the selector filters
  client-side, so it is invisible today); `api/appleListPickerImages.js` and
  `api/appleMessagesImages.js` are superseded by the `appleAmb*` clients.
- Pre-existing template-builder gap: the UI's `payment` block (`ContentBlockList`
  creates `blockType: 'payment'`, `ContentBlockEditor` maps `payment`) does not
  match the model (`TemplateContentBlock::BLOCK_TYPES` has `payment_request`,
  and `ContentBlockEditor` has no `payment_request` mapping). A payment block
  saved from the builder fails validation, and one loaded from a bot-created
  template falls back to the text editor. Composer payments use
  `ApplePaymentModal`/`payment_request` and are unaffected. Do not treat a
  payment-block failure as a 4.20.3 regression; decide on a separate fix.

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
- `bin/rails db:schema:dump` followed by `git diff --exit-code db/schema.rb`
  (proves the monkey-patched schema dumper still emits extensions, triggers,
  indexes and the fork tables).
- Write `docs/reference/rails-upgrades/8-0.md` from the `7-2.md` template:
  Ruby 3.4.13, Rails 8.0.5.2, administrate 1.0/Sprockets, the i18n loader,
  ActiveStorage serialization, the 24 migrations, preflight/storage-smoke
  commands, canary order and rollback. Mark the 8.0 checkpoint as shipped in
  `assessment.md`; Rails 8.1 remains future work.
- Update `script/check_amb_sync.sh` only if a new AMB invariant appears; it
  already includes the v4.20.3 layout checks.

## Verification gate (after every phase from 2 onward)

```bash
./script/check_amb_sync.sh                     # AMB invariants
bundle exec rails zeitwerk:check
bundle exec rails db:abort_if_pending_migrations
EXPECTED_RAILS_VERSION=8.0.5.2 EXPECTED_CONFIG_DEFAULTS=7.0 \
  EXPECTED_SIDEKIQ_VERSION=7.3.10 EXPECTED_AZURE_SERVICE=AzureBlob \
  bundle exec rails runner script/rails_upgrade/preflight.rb   # after db:migrate
RAILS_UPGRADE_ALLOW_STORAGE_WRITE=true RAILS_UPGRADE_STORAGE_SERVICE=local \
  bundle exec rails runner script/rails_upgrade/active_storage_smoke.rb
pnpm exec vite build && pnpm test
bundle exec rspec spec/services/apple_messages_for_business \
  spec/jobs/apple_messages_for_business \
  spec/jobs/webhooks/apple_messages_for_business_events_job_spec.rb \
  spec/models/apple_invitation_opt_out_spec.rb \
  spec/models/channel spec/controllers/api/v1/accounts/conversations
bundle exec rails runner script/test_amb_bot.rb -- INBOX_ID CONVERSATION_ID --dry-run   # summary only; exits 0
bundle exec rails runner 'puts [MessageTemplate, TemplateContentBlock, TemplateChannelMapping, TemplateUsageLog, SharedAppleImage, AppleListPickerImage].map(&:name).join(", ")'   # Zeitwerk + template models
bundle exec rake templates:validate            # template data integrity
bash docs/apple-messages/scripts/test/test_apple_integration.sh   # static wiring check; exits 0
node docs/apple-messages/scripts/test/test_url_splitting.js       # regex demo; exits 0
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

## Deploy and dev-tooling review

Production is the Synology NAS (`docker-compose.nas.yml`, see
`docs/sync/prod-sync-guide.md`).

### `script/deploy-nas.sh` + `Dockerfile.production`

- The script builds **`Dockerfile.production`** (not `docker/Dockerfile`), so the
  Rails 8 runtime changes must be applied there too: bump `ruby:3.4.12-slim` →
  `3.4.13-slim` in `Dockerfile.production` and
  `Dockerfile.production.lightweight`, add `ENV VIPS_BLOCK_UNTRUSTED=1`, and
  keep `imagemagick` + `libvips42`. Bundler `2.5.16` still matches the lockfile.
- `rails assets:precompile || true` silently swallows Sprockets failures. With
  `sprockets-rails` and administrate 1.0 newly in the bundle, run the build once
  without `|| true` (or inspect that layer's log) before trusting the image. The
  Vite asset stage already fails loudly.
- The build fingerprint covers HEAD plus the dirty tree; after the merge commit
  the cached image is correctly invalidated.
- Cert sync already handles `certs/apple_pay`, so the committed Apple Pay domain
  association rotation ships with this deploy.

### NAS migration sequencing

- `docker-compose.nas.yml` starts web with `bundle exec rails db:prepare` and
  starts the worker on `web: service_started` (not healthy). With 24 new
  migrations — including inline data jobs, `SET STORAGE` and concurrent index
  builds — the worker can boot against a half-migrated schema.
- Recommended deploy order: take a DB dump, then run a one-off migration while
  the old containers are still up:

  ```bash
  ssh -p 24 mdu@taborator.rhaps.net \
    'cd /volume1/docker/chatwoot && docker compose -f docker-compose.nas.yml --env-file .env.production run --rm \
       -e POSTGRES_STATEMENT_TIMEOUT=600s web bundle exec rails db:migrate'
  ```

  then run `./script/deploy-nas.sh`. Alternatively change the worker dependency
  to `web: {condition: service_healthy}`. The `Procfile` release phase already
  uses `POSTGRES_STATEMENT_TIMEOUT=600s`; the NAS web command does not.
- After deploy, run `Migration::BackfillConversationLastMessageAtJob` per account
  (nothing enqueues it automatically).

### Post-deploy AMB smoke

Once the canary web and worker are healthy, run the bot smoke against a
dedicated canary conversation (see Testing scripts): `--dry-run` first, then one
real trigger per feature family. A trigger that was green before the deploy and
fails now is a rollback signal. This is the functional smoke the NAS README lists
as missing; the runner writes messages, so never point it at a customer
conversation. Pair it with the HTTP checks the preflight does not cover
(`/health`, the Apple Pay domain-association file and a malformed webhook POST
that must not return 5xx).

### Rollback

Take a DB dump before running the 24 migrations; several are not reversible
(feature-flag bulk update, company domain normalisation, removed copilot
settings).

`deploy-nas.sh` retags `chatwoot:nas-web` / `chatwoot:nas-worker` in place;
`docker load` replaces the same tags, so there is no previous-version tag by
default. Before the transfer, snapshot the running images on the NAS:

```bash
ssh -p 24 mdu@taborator.rhaps.net \
  'docker tag chatwoot:nas-web chatwoot:nas-web-pre-4.20.3 && docker tag chatwoot:nas-worker chatwoot:nas-worker-pre-4.20.3'
```

On the NAS, `docker` may not be on the non-interactive SSH `PATH`; `deploy-nas.sh`
prints the detected binary (`=== NAS docker: …`), substitute it if the tag
command fails.

Rollback is then retag + `compose up -d` with the `*-pre-4.20.3` images. Because
the Rails 8 bump changes the base image, this is the only rollback path — a gem
downgrade without the old image will not boot.

### `script/dev-server.sh`

- It reads the required Ruby from `.ruby-version` at runtime, so bumping the file
  to `3.4.13` is enough; install it first (`rbenv install 3.4.13`) or the script
  aborts with the expected-version message.
- It starts Rails (`:10750`), Sidekiq, Vite via `bin/vite dev` (`:3036`) and the
  fork's Playwright scraper. `vite_ruby` and the Node pin are unchanged in
  4.20.3, so no script change is needed.
- Run `bin/rails db:migrate` before `./script/dev-server.sh start`; a Rails 8
  boot failure (for example a leftover keyword `enum`) shows up as "Rails
  process terminated unexpectedly" followed by the `log/rails.log` tail.

## Testing scripts and upgrade gates

Upstream-owned scripts (tracked; `preflight.rb` is updated by Phase 0+1):

- `script/rails_upgrade/preflight.rb` — 4.20.3 adds
  `check_rails_8_compatibility`: administrate `= 1.0.0`, groupdate `>= 6.8.0`,
  rails-i18n `~> 8.0`, `app_account_path(1) == '/app/accounts/1'` and
  `ActiveSupport.to_time_preserves_timezone == :zone`. It also checks pending
  migrations, required columns, decryptability of every encrypted attribute,
  ActiveStorage service names and an optional blob. Run it with the env block in
  the verification gate on a dev DB, on the production replica before the
  maintenance window, and again after deploy. Use
  `PREFLIGHT_MAX_ENCRYPTED_ROWS=1000` for a bounded rehearsal and omit it for the
  final run.
- `script/rails_upgrade/active_storage_smoke.rb` — uploads, reads and purges one
  uniquely named blob. Run it for `local` (NAS) and for `microsoft`/S3/GCS if
  those services are enabled. It refuses to write without
  `RAILS_UPGRADE_ALLOW_STORAGE_WRITE=true`.
- `script/check-docs-links.sh` — docs link guard (baseline: 111 known-broken);
  run it after adding `docs/reference/rails-upgrades/8-0.md`.

Fork-local AMB scripts (gitignored; see Pre-flight):

| Script | What it proves | Gate |
|---|---|---|
| `script/test_amb_bot.rb` | fires all 31 Acoustic House triggers (see `docs/apple-messages/AMB_BOT_SMOKE_TEST.md`) | yes, `--dry-run` |
| `script/test_construct_payload_maps.rb` | maps.apple rich-link payload construction | manual, live MSP |
| `script/test_image_fetch_service.rb` | `SharedAppleImage`/`ImageFetchService` plus ActiveStorage download and base64 | yes, dev |
| `script/check_last_timepicker_payload.rb` | stored `apple_msp_payload.interactiveData.images` | manual |
| `script/check_time_picker_image.rb` | `time_picker_lesson` exists in inbox-scoped and shared images | manual |

These scripts print results but do not exit non-zero — `test_amb_bot.rb` ends
with a summary, and `test_image_fetch_service.rb`/the `check_*` scripts have no
exit code. Add `exit 1 if failed.any?` (and equivalents) before treating them as
CI gates; until then read the summary in the gate output.

### AMB bot smoke test (`AMB_BOT_SMOKE_TEST.md`)

`docs/apple-messages/AMB_BOT_SMOKE_TEST.md` is the design doc for the runner: 31
triggers (14 keyword, 16 interactive, 1 form response) covering every Acoustic
House feature — list/time picker, quick reply, form, Apple Pay, wallet,
authentication, iMessage app, App Clip, rich link, AR/USDZ and invitations.

- It writes real `Message` rows and resets conversation `custom_attributes` (bot
  state), so point it at a dedicated test conversation. `--dry-run` stubs the
  Apple MSP POSTs; the real run sends to a device.
- Pass criterion: `Summary: 31/31 succeeded` with no `Failed:` block; the runner
  exits 0 either way, so read the output.
- Rails 8 touchpoints: the AMB content types (including `apple_form_response`)
  must survive the enum conversion; message activity now runs through
  `before_commit`/`record_message_activity!`; outgoing sends still go through
  `MessageBuilder`/`SendMessageService`.
- `--dry-run` stubs only `HTTParty.post`; triggers that fetch Maps/rich-link
  metadata or use the Playwright scraper still need network.
- Run after Phase 5, and post-deploy on the canary: `--dry-run` first, then one
  real trigger per feature family (`list_picker`, `time_0319`, `applepay_1018`,
  `wallet`, `authentication`).

Tracked docs scripts:

- `docs/apple-messages/scripts/test/test_apple_integration.sh` — static grep
  check of inbox/controller/job/route/frontend wiring; it passes 8/8 today and
  is an early warning when the conflict files change. Extend it with template
  endpoints after the merge.
- `docs/apple-messages/scripts/test/test_url_splitting.js` — pure Node test of
  the URL-splitting regex; passes today, but duplicates the app logic instead of
  importing it.
- Both of these also exit 0 regardless of the result (the integration script
  prints a percentage, the URL script prints a demo). Harden them with `exit 1` /
  `process.exit(1)` before wiring them into CI.
- `docs/apple-messages/scripts/utilities/*.rb` are stale: they call
  `require_relative 'config/environment'`, which resolves inside the docs folder
  and fails. Do not add them to the gate.

Spec coverage:

- Backend AMB: 8 specs — 5 under `spec/services/apple_messages_for_business`,
  2 under `spec/jobs/` (send/auth and the webhook-events job) and
  `spec/models/apple_invitation_opt_out_spec.rb`; included in the gate.
  `spec/controllers/apple_app_spec.rb` is the unrelated iOS app-site endpoint.
- No specs exist for the unified template stack or the bot-template API; rely on
  `rake templates:validate`, the bot dry-run and the Phase 6g manual matrix.
- Frontend: `pnpm test` covers shared components; there is no Apple
  template-builder spec, so the builder matrix is the gate.

## Open questions

- Ruby **3.4.13** vs 3.4.12: resolved by staying on **3.4.12**. The 3.4.13
  build fails on this machine (OpenSSL `--libdir` layout and a sandboxed
  `dtrace` probe); every pin is consistently on 3.4.12.
- Track `script/test_amb_bot.rb` (and the other AMB checks) with `git add -f`, or
  keep them local-only as today?
- `config.load_defaults`: upstream stays on 7.0 despite Rails 8. Follow upstream
  for this sync and revisit new-framework defaults separately.
- Keep the unused `posthog-js` / `vue-virtual-scroller` frontend entries or drop
  them now? Previous sync left them; dropping is a one-line cleanup if nothing
  imports them.
- Is `pgvector` available in production? The new storage migration works on the
  fork's `text` column, but `down` and future embedding features assume it.
- The classic-copilot removal is upstream-wide; confirm the fork does not use
  `Captain::Copilot::*` or the deleted copilot components outside AMB.

## Execution log (branch `sync/v4.20.3`)

Implemented in seven commits (`23db5cc5f0` … `02eeeaab29`), Rails **8.0.5.2**.

Deviations from the plan:

- Ruby stayed **3.4.12** (see Open questions). `.ruby-version`, Gemfile,
  lockfile, Dockerfiles, CI, devcontainer and deployment units all agree.
- Rails 8's ImageMagick policy required **mini_magick 5.4.1** and
  **image_processing 1.14.0**; `config/initializers/mini_magick.rb` no longer
  overrides the CLI (MiniMagick 5 auto-detects ImageMagick 7). The AMB PNG
  encoder was exercised against this stack.
- The `00_suppress_secrets_deprecation` shim was removed; Rails 8 boots with and
  without `SECRET_KEY_BASE`.

Verification actually run:

- `script/rails_upgrade/preflight.rb` (Rails 8.0.5.2, defaults 7.0, Sidekiq
  7.3.10, Administrate 1.0.0, groupdate 6.8.0, rails-i18n 8.0.2): all 19 checks
  PASS, including `app_account_path(1) == '/app/accounts/1'` and
  `to_time_preserves_timezone == :zone`.
- `rails zeitwerk:check`, `rails routes`, `db:abort_if_pending_migrations`,
  stable `db:schema:dump` (`ActiveRecord::Schema[8.0]`, version
  `2026_11_25_100456`); all 24 migrations applied to the dev database.
- `script/check_amb_sync.sh` (all AMB, template and layout invariants),
  `test_apple_integration.sh` (8/8), `test_url_splitting.js`.
- AMB specs: **47 examples, 0 failures**. Core model specs: 360 examples, 1
  known pre-existing failure (`message_spec.rb:153` expects upstream's
  `push_event_data` without the fork's `apple_msp_payload`).
- `vite build --mode production` succeeds (39.8s); ESLint on the changed
  frontend files has 0 errors and 1 upstream raw-text warning (`·`).
- AMB bot smoke: **31/31 succeeded** in `--dry-run` against a dev AMB
  conversation.
- ActiveStorage local write/read/purge smoke PASS.
- `rake templates:validate` still reports the dev database's legacy templates
  as not migrated (20 Apple Messages templates, 2 canned responses). That is
  pre-existing data state; run the unified-template migration separately.
- `rubocop` reports 17 pre-existing AMB complexity/line-length offenses
  (`messages_controller.rb`, `attachment.rb`); no new offense from this sync.

Remaining operational work:

- Deploy using `docs/reference/rails-upgrades/8-0.md`: DB dump, image snapshot,
  one-off `db:migrate`, canary web/worker, AMB smoke, then the
  `BackfillConversationLastMessageAtJob` per account.
- The template-builder `payment` block still mismatches the model's
  `payment_request` type (pre-existing; see Phase 6g).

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
