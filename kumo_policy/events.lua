-- kumo_policy/events.lua
-- This policy handles delivery events (bounces, feedback loops)
-- and sends them to the control plane via webhook for processing and analytics.
-- This creates the crucial "closed-loop" feedback system.
-- Date: 2026-12-17
-- Author: Gemini Advanced Agent

local kumo = require 'kumo'
local http = require 'http'

-- The API endpoint in our FastAPI backend that will receive the event data.
local WEBHOOK_URL = 'http://127.0.0.1:8000/api/v1/webhooks/delivery-event'

--[[
  This is the core event handling function.
  It is called for both bounce and FBL events, constructs a JSON payload,
  and sends it to the backend via an HTTP POST request.
--]]
local function log_event(event_name, msg)
  local recipient = msg:get_recipient()
  local metadata = msg:get_meta() or {}
  local campaign_id = metadata.campaign_id or 'unknown'

  -- Construct the JSON payload for the webhook.
  local event_data = {
    event_type = event_name, -- 'bounce' or 'fbl'
    recipient = recipient.email,
    campaign_id = campaign_id,
    bounce_classification = msg:get_bounce_classification(), -- e.g., 'HardBounce', 'SoftBounce'
    feedback_report = msg:get_feedback_report(), -- ARF report for FBLs
  }

  -- Log the event locally in KumoMTA logs for real-time debugging.
  kumo.log.info(string.format(
    'Event: %s for %s, campaign %s. Sending webhook to %s',
    event_name,
    recipient.email,
    campaign_id,
    WEBHOOK_URL
  ))

  -- Asynchronously send the event data to our backend API.
  -- The `http.request` function is non-blocking.
  local ok, res = http.request('POST', WEBHOOK_URL, {
    headers = { ['Content-Type'] = 'application/json' },
    body = kumo.json.encode(event_data),
  })

  if not ok then
    kumo.log.error(string.format('Failed to send webhook for %s: %s', recipient.email, res))
  end
end

-- Register the event handlers with KumoMTA's event system.
-- These will fire automatically whenever KumoMTA processes a bounce or a feedback loop report.
-- Reference: https://docs.kumomta.com/reference/events/

kumo.on('smtp_server_message_bounced', function(msg)
  log_event('bounce', msg)
end)

kumo.on('smtp_server_delivery_feedback', function(msg)
  log_event('fbl', msg)
end)