# AI Concierge MVP — Design Spec

Date: 2026-07-01
Status: Superseded by [2026-07-06-ai-assistant-captain-parity-design.md](2026-07-06-ai-assistant-captain-parity-design.md)

## Context

Chatwoot's Enterprise Edition ships "Captain," an AI customer-service agent, but its
implementation lives entirely under `enterprise/` and requires a paid Chatwoot Enterprise
subscription to run in production. Per prior architectural decisions
([[project-chatwoot-customization-architecture]]), inHom will not license or use Captain
directly — instead we build our own equivalent under `custom/`, using Captain's
architecture only as reference inspiration (no shared class names, prompts, or code).

This spec covers the MVP of that custom feature: an AI concierge that understands a
product (a real-estate project for inHom's customers, or inHom's own media/software
package offering for inHom itself), gives customers a preliminary answer when they ask
questions, and hands off qualified/interested leads to a human agent with an AI-written
summary.

The platform is used across verticals (real estate developers as customers, inHom itself
selling media packages), so nothing in this design may hardcode real-estate-specific
vocabulary, fields, or logic — the assistant, its data model, and its prompts must be
product-agnostic.

## Goals

- A customer messaging into a configured inbox gets an AI-generated preliminary reply
  grounded only in that inbox's configured product knowledge text.
- When the AI judges the customer is a qualified/interested lead, it hands the
  conversation to a human agent with an AI-written summary note, instead of leaving the
  human to re-read the full transcript cold.
- Ship with the smallest infrastructure footprint that satisfies the above — no vector
  store, no embeddings, no multi-product-per-inbox disambiguation.

## Non-goals (explicitly out of scope for this MVP)

- Vector search / RAG / pgvector — deferred until a real inbox's product knowledge
  exceeds what fits in a single prompt.
- One inbox handling multiple distinct products at once (e.g. multiple building
  projects sharing one LINE OA) — MVP is strictly one inbox ↔ one assistant.
- Captain-equivalent features: Scenarios (sub-agent routing), Custom Tools (outbound
  API function-calling), Copilot (agent-assist drafting), response quality feedback,
  idle-conversation auto-resolution.
- Self-serve admin UI for configuring an assistant — MVP config is done directly via
  Rails console / a minimal internal API, not a dashboard screen.
- Any channel other than the website live-chat widget.

## Architecture

Chatwoot core already exposes the extension points Captain itself uses to attach to
core behavior, without modifying core files:

- `ChatwootApp.extensions` (`lib/chatwoot_app.rb`) automatically includes `"custom"`
  once a `custom/` directory exists on disk, alongside `"enterprise"`. The
  `prepend_mod_with` / `include_mod_with` mechanism
  (`config/initializers/01_inject_enterprise_edition_module.rb`) already resolves
  modules from every extension namespace, so a `Custom::` module is picked up the same
  way an `Enterprise::` one is — no changes needed there.
- **Prerequisite (one-time, unlocks all future `custom/` work):** `config/application.rb`
  currently only wires `enterprise/` into Rails' eager load paths (lines 43–53). Add the
  equivalent lines for `custom/` (`custom/app/**`, `custom/lib`, `custom/listeners`,
  `custom/app/views`, `custom/config/initializers`).
- **Trigger point:** every new message runs
  `MessageTemplates::HookExecutionService.new(message: self).perform`
  (`app/models/message.rb:441`), and that service ends with
  `MessageTemplates::HookExecutionService.prepend_mod_with('MessageTemplates::HookExecutionService')`.
  We add `custom/app/services/custom/message_templates/hook_execution_service.rb`
  defining `Custom::MessageTemplates::HookExecutionService`, prepended the same way
  Enterprise's Captain hook is. Its `trigger_templates` calls `super` first, then checks:
  inbox has an enabled assistant configured, conversation is `pending`, message is
  `incoming` → enqueues a background job.
- **Handoff:** reuse core, non-Captain-specific `Conversation#bot_handoff!`
  (`app/models/conversation.rb:166`) — sets `waiting_since`, reopens the conversation
  (`open!`), dispatches the `CONVERSATION_BOT_HANDOFF` event. No custom state machine
  needed.
- **Inbox association:** mirror the established pattern in
  `enterprise/app/models/enterprise/concerns/inbox.rb` /
  `enterprise/app/models/captain_inbox.rb` — add
  `custom/app/models/custom/concerns/inbox.rb` defining `Custom::Concerns::Inbox`
  (included via the existing `Inbox.include_mod_with('Concerns::Inbox')` call already
  present in `app/models/inbox.rb:271`), giving `Inbox` a `has_one :ai_concierge_assistant`.

## Data model

One new table, one new model, no join table needed since the relationship is 1:1 for
this MVP:

```
custom_ai_concierge_assistants
  account_id       bigint, not null
  inbox_id         bigint, not null, unique index (enforces 1:1)
  name             string, not null      # display name shown to agents
  knowledge_text   text, not null        # free-form product/service description
  handoff_message  text                  # optional override; falls back to a default i18n string
  enabled          boolean, default true
  created_at / updated_at
```

No structured fields for price, floor plan, unit count, etc. — deliberately, since the
same table must describe a real-estate project for one customer and inHom's own media
package for another.

## Data flow

1. Customer sends a message into the website live-chat widget.
2. Core dispatches to `MessageTemplates::HookExecutionService#trigger_templates`;
   our prepended module checks: inbox has an enabled `ai_concierge_assistant`,
   conversation is `pending`, message is `incoming`.
3. If matched, enqueue a background job (ActiveJob/Sidekiq) — never call the LLM
   synchronously in the request/message-creation path.
4. The job builds a prompt from: the assistant's `knowledge_text`, a fixed system
   instruction (see Prompt design below), and the conversation's message history
   (excluding private notes).
5. Call the configured LLM via the existing `RubyLLM` integration
   (`lib/llm/config.rb`), requesting a structured JSON response using the existing
   `ruby_llm-schema` gem: `{ reply: string, ready_for_handoff: boolean, handoff_summary: string }`.
6. Always post `reply` as an outgoing message to the customer.
7. If `ready_for_handoff` is true: create a private note containing `handoff_summary`,
   then call `conversation.bot_handoff!`.
8. Once handed off, the conversation is no longer `pending`, so step 2's guard
   prevents the AI from responding to further messages on that conversation.

## Prompt design

System prompt is a single fixed template — no per-vertical branching, no scenario
routing:

> You are the assistant for {name}. Here is the information about this product/service:
> {knowledge_text}. Only answer using the information above — do not invent anything not
> stated. If you're unsure, or the customer shows strong interest or buying intent (wants
> to discuss further, asks for detailed pricing, wants to leave contact info to continue
> the conversation), set `ready_for_handoff` to true and write a 1–2 sentence
> `handoff_summary`.

Deliberately generic wording (no "schedule a viewing," no real-estate-specific intent
signals) so the same prompt template works for a building project or for inHom's own
media-package sales conversations. Naming throughout the implementation (classes, table,
i18n keys) must stay vertical-agnostic — no `Property`, `Building`, or similar.

## Error handling

- LLM call times out or errors → log it, skip posting a reply, and go straight to
  handoff (`bot_handoff!` + a generic "connecting you with a team member" message) rather
  than leaving the customer waiting.
- LLM response is malformed / missing required JSON fields → treated the same as a
  failure: handoff, no reply posted.

## Configuration (MVP)

No dashboard UI. An engineer or ops person creates the
`custom_ai_concierge_assistants` row directly (Rails console or a minimal internal
endpoint) when onboarding a new inbox. A self-serve settings screen is deferred until
the AI's answer quality and handoff behavior are validated.

## Testing plan

- Model validation specs for `Custom::AiConcierge::Assistant` (uniqueness on
  `inbox_id`, presence validations).
- Request/job spec for the hook: confirm the background job is enqueued only when
  inbox has an enabled assistant + conversation pending + message incoming, and not
  enqueued otherwise (no assistant configured, conversation already open, private note,
  outgoing message).
- Job spec for the response-generation job: stub the LLM call, assert (a) reply always
  posted, (b) `bot_handoff!` and private note only created when `ready_for_handoff` is
  true, (c) failure/malformed-response path triggers handoff without posting a reply.
- Manual verification in the browser: website live-chat widget end-to-end for both the
  "answered" and "handed off" paths.

## Future extensions (not now, but the design shouldn't preclude them)

- Swap `knowledge_text` for a RAG/vector-backed knowledge store if a single product's
  content outgrows prompt context.
- Multi-product-per-inbox disambiguation.
- Self-serve configuration UI.
- Scenario-style routing, custom outbound tools, agent-assist copilot.
