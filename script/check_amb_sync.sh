#!/usr/bin/env bash
# Post-merge guard for upstream syncs: verifies the AMB invariants documented in
# docs/sync/phase-7-summary.md, docs/sync/v4.19.1/UPGRADE_PLAN.md and
# docs/sync/v4.20.3/UPGRADE_PLAN.md still hold.
# Usage: script/check_amb_sync.sh   (exit 1 if any check fails)
cd "$(git rev-parse --show-toplevel)" || exit 1

FAIL=0
J=app/javascript/dashboard
REPLY_BOX=$J/components/widgets/conversation/ReplyBox.vue

has()  { grep -qE -- "$1" "$2" 2>/dev/null; }
pass() { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; FAIL=1; }
must()    { if has "$2" "$3"; then pass "$1"; else fail "$1  [$2 missing in $3]"; fi; }
mustnot() { if has "$2" "$3"; then fail "$1  [$2 found in $3]"; else pass "$1"; fi; }
must_file()   { if [ -f "$2" ]; then pass "$1"; else fail "$1  [$2 missing]"; fi; }

echo "ReplyBox.vue"
mustnot "no ResizableTextArea"                       'ResizableTextArea' $REPLY_BOX
must    "addIntoEditor uses updateEditorSelectionWith" 'updateEditorSelectionWith = content' $REPLY_BOX
mustnot "list_picker detection not gated on images"  '^[^/]*\(?(content|contentAttrs\??)\.?(attributes)?\.?sections *&& *\(?(content|contentAttrs)' $REPLY_BOX
must    "clearMessage appends signature by channel"  'effectiveChannelType' $REPLY_BOX
must    "TemplateSelector wired in"                  'TemplateSelector' $REPLY_BOX
mustnot "no AIAssistanceButton leftovers"            'AIAssistanceButton' $J/components/widgets/WootWriter/ReplyBottomPanel.vue
must    "AppleMessagesButton in bottom panel"        'AppleMessagesButton' $J/components/widgets/WootWriter/ReplyBottomPanel.vue

echo "Composer"
# TDZ: no watch() on listPickerData before its declaration (Vite 6 keeps TDZ strict)
C=$J/components/widgets/conversation/ReplyBox/AppleMessagesComposer.vue
decl=$(grep -n 'const listPickerData = ref' $C | head -1 | cut -d: -f1)
early=$(grep -nE 'watch\(.*listPickerData' $C | head -1 | cut -d: -f1)
if [ -n "$decl" ] && { [ -z "$early" ] || [ "$early" -gt "$decl" ]; }; then pass "listPickerData declared before any watch"; else fail "listPickerData watch before declaration (TDZ)"; fi

echo "Settings / navigation"
must "Settings.vue shows AMB configuration tab"      'isAnAppleMessagesForBusinessChannel' $J/routes/dashboard/settings/inbox/Settings.vue
must "ChannelName.vue i18nMap has AMB"               "Channel::AppleMessagesForBusiness" $J/routes/dashboard/settings/inbox/components/ChannelName.vue
must "Sidebar has Apple templates entry"             'apple_message_templates_list' $J/components-next/sidebar/Sidebar.vue
must "settings.routes registers apple templates"     'appleMessageTemplates' $J/routes/dashboard/settings/settings.routes.js
must "settings.routes registers upstream templates"  'templates\.routes' $J/routes/dashboard/settings/settings.routes.js
must "ChannelList offers AMB"                        'apple' $J/routes/dashboard/settings/inbox/ChannelList.vue
must "inbox.js knows AMB"                            'AppleMessagesForBusiness' $J/helper/inbox.js
must "Message.vue routes Apple bubbles"              'Apple' $J/components-next/message/Message.vue
must "editor.js exports WIDGET_BUILDER_EDITOR_MENU_OPTIONS" 'export const WIDGET_BUILDER_EDITOR_MENU_OPTIONS' $J/constants/editor.js

echo "Templates / custom views"
T=$J/routes/dashboard/settings/apple-message-templates
must "template CRUD routes present"                  'resources :templates' config/routes.rb
must "template render/copy routes present"           'from_apple_message' config/routes.rb
must "bot template routes present"                   'bot_templates' config/routes.rb
must "shared apple image routes present"             'shared_apple_images' config/routes.rb
must "template image validation route present"       'validate_images' config/routes.rb
must "MessageTemplate model present"                 'class MessageTemplate' app/models/message_template.rb
must "templates controller present"                  'class Api::V1::Accounts::TemplatesController' app/controllers/api/v1/accounts/templates_controller.rb
must "bot templates use the access-token auth"       'authenticate_access_token!' app/controllers/api/v1/accounts/bot_templates_controller.rb
must "messageTemplates store registered"             'messageTemplates' $J/store/index.js
must "template builder wired in routes"              'apple_message_template_new' $T/apple-message-templates.routes.js
must "template builder renders content blocks"       'ContentBlockList' $T/TemplateBuilder.vue
must "composer wired into the Apple button"          'AppleMessagesComposer' $J/components/widgets/AppleMessagesButton.vue
must "campaign uses the invitation template picker"  'InvitationTemplatePicker' $J/components-next/Campaigns/Pages/CampaignPage/AppleMessagesCampaign/AppleMessagesCampaignForm.vue
must "template builder i18n keys present"            'LIST_PICKER_BLOCK' $J/i18n/locale/en/templates.json
for t in message_templates template_content_blocks template_channel_mappings template_usage_logs apple_list_picker_images shared_apple_images; do
  must "schema keeps $t" "create_table \"$t\"" db/schema.rb
done
mustnot "dead settings/templates/template.routes not wired" 'templates/template\.routes' $J/routes/dashboard/settings/settings.routes.js

echo "i18n / upstream 4.20.x layout"
must_file "appleMessages.json ships in the en locale" $J/i18n/locale/en/appleMessages.json
# v4.20.3 deleted every locale index.js in favour of one import.meta.glob loader.
# Before the merge the old file exists; after it is gone the loader must cover en.
if [ -e "$J/i18n/locale/en/index.js" ]; then
  pass "en/index.js still present (pre-4.20.3 tree)"
else
  must "i18n loader globs locale JSON"       'import\.meta\.glob' $J/i18n/index.js
  must "i18n loader includes the en glob"    '\./locale/en/\*\.json' $J/i18n/index.js
fi

echo "Backend"
S=app/services/apple_messages_for_business/message_processor_service.rb
must "send_regular_message skips immediate SendReplyJob" 'skip_send_reply_job\] = true' $S
must "message_builder honours skip_send_reply_job"   'skip_send_reply_job' app/builders/messages/message_builder.rb
must "message send_reply honours @skip_send_reply_job" '@skip_send_reply_job' app/models/message.rb
must "AMB content types kept in message.rb"          'apple_invitation' app/models/message.rb
must "Channel::AppleMessagesForBusiness model present" 'class' app/models/channel/apple_messages_for_business.rb
must "AMB routes present"                            'apple_messages' config/routes.rb
must "inboxes_controller includes an existing health concern" 'Concerns::(Whatsapp|Inbox)HealthManagement' app/controllers/api/v1/accounts/inboxes_controller.rb
must "inbox JSON exposes AMB fields"                 'apple_messages_for_business' app/views/api/v1/models/_inbox.json.jbuilder

# Rails 8 (v4.20.3) removed the keyword form of enum. Guard the models the fork
# edits by hand, because a keyword enum there fails at boot, not at merge time.
if grep -qE "^    rails \(8\." Gemfile.lock 2>/dev/null; then
  must "upstream Rails 8 preflight is present" 'check_rails_8_compatibility' script/rails_upgrade/preflight.rb
  offenders="$(git grep -lE '^[[:space:]]*enum [[:alnum:]_]+:' -- app enterprise lib 2>/dev/null || true)"
  if [ -n "$offenders" ]; then
    fail "keyword enum remains (Rails 8): $(echo "$offenders" | tr '\n' ' ')"
  else
    pass "no keyword enum syntax (Rails 8)"
  fi
fi

echo "Hygiene"
if git grep -nE '^(<<<<<<<|>>>>>>>) ' -- app lib config enterprise db spec ':!*.md' >/dev/null; then fail "conflict markers present"; else pass "no conflict markers"; fi
# imports of files that upstream deleted (v4.19.1, v4.20.3): dangling imports break `vite build`
for dead in keyboardEventListenerMixins useLabelSuggestions LabelSuggestion SocialIcons \
            snoozeDateParser WhatsappAccessRequestDialog CallBusinessHoursSettings \
            CallRecordingSettings CopilotThinkingBlock ToggleCopilotAssistant; do
  if [ ! -e "$(git ls-files "*${dead}*" | head -1)" ] || [ -z "$(git ls-files "*${dead}*")" ]; then
    if git grep -nE "import .*${dead}" -- app/javascript >/dev/null; then fail "dangling import of ${dead}"; else pass "no dangling import of ${dead}"; fi
  fi
done
# administrate 1.0 (v4.20.3) dropped the belongs_to_search field
if ! has 'administrate-field-belongs_to_search' Gemfile; then
  if git grep -nE '\bBelongsToSearch\b' -- app enterprise >/dev/null; then fail "dangling BelongsToSearch field"; else pass "no dangling BelongsToSearch field"; fi
fi

echo
if [ $FAIL -eq 0 ]; then echo "AMB sync guard: all checks passed"; else echo "AMB sync guard: FAILURES above"; exit 1; fi
