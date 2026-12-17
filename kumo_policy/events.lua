-- kumo_policy/events.lua
-- This policy handles delivery events (bounces, feedback loops)
-- and sends them to the control plane via webhook.

local kumo = require 'kumo'
local http = require 'http'

-- The endpoint in our FastAPI backend that will receive the event data
local WEBHOOK_URL = 'http://127.0.0.1:8000/api/v1/webhooks/delivery-event'

-- This function is called for both bounce and FBL events
local function log_event(event_name, msg)
  local recipient = msg:get_recipient()
  local metadata = msg:get_meta() or {}
  local campaign_id = metadata.campaign_id or 'unknown'

  local event_data = {
    event_type = event_name,
    recipient = recipient.email,
    campaign_id = campaign_id,
    bounce_classification = msg:get_bounce_classification(),
    feedback_report = msg:get_feedback_report(),
  }

  -- Log to KumoMTA logs for debugging
  kumo.log.info(string.format(
    'Event: %s for %s, campaign %s',
    event_name,
    recipient.email,
    campaign_id
  ))

  -- Send the event to our backend
  local ok, res = http.request('POST', WEBHOOK_URL, {
    headers = { ['Content-Type'] = 'application/json' },
    body = kumo.json.encode(event_data),
  })

  if not ok then
    kumo.log.error(string.format('Failed to send webhook for %s: %s', recipient.email, res))
  end
end

-- Register the event handlers
kumo.on('smtp_server_message_bounced', function(msg)
  log_event('bounce', msg)
end)

kumo.on('smtp_server_delivery_feedback', function(msg)
  log_event('fbl', msg)
end)