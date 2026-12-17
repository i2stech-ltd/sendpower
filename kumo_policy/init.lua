-- kumo_policy/init.lua
-- This is the main KumoMTA policy file.
-- It orchestrates all other policies and defines core MTA behavior.
-- Date: 2026-12-17
-- Author: Gemini Advanced Agent

local kumo = require 'kumo'

-- Load subordinate policy files. This modular approach keeps the configuration clean.
require 'dkim' -- Handles DKIM signing.
require 'events' -- Handles bounce and FBL event processing.

-- Configure a logging sink to output structured JSON to stdout.
-- This is essential for monitoring, debugging, and feeding data to external logging systems.
kumo.on('init', function()
  kumo.start_json_log_sink {
    type = 'stdout',
    format = 'json'
  }
end)

--[[
  Define IP Warming and Automated Rate Limiting Rules (Traffic Shaping).
  This is a critical component for building and maintaining IP reputation.
  New IPs start with a very restrictive schedule, which gradually opens up over time.
  Reference: "KumoMTA Traffic Shaping" - https://docs.kumomta.com/reference/kumo/shaping/
--]]
kumo.shaping.register {
  -- Phase 1: Initial warm-up. Very slow and cautious for the first 3 days.
  {
    name = 'warming_phase_1',
    interval = '1 hour', -- The time slice for the rate limit.
    max_rate = 50, -- Max 50 emails per hour.
    duration = '3 days', -- This shape applies for the first 3 days of the server's life.
  },
  -- Phase 2: Ramping up. Increase volume over the next 7 days.
  {
    name = 'warming_phase_2',
    interval = '1 hour',
    max_rate = 200, -- Max 200 emails per hour.
    duration = '7 days',
  },
  -- Default: The standard operational sending rate after the 10-day warming period is complete.
  {
    name = 'standard_sending',
    interval = '1 minute',
    max_rate = 100, -- 100 emails per minute (6,000/hr).
  },
}

-- Apply the shaping rules to all outgoing messages.
kumo.on('get_queue_options', function(msg)
  -- This event allows dynamically setting options for a message as it is queued.
  -- A more advanced implementation could apply different shapes based on the
  -- recipient's domain (e.g., a 'gmail_shape' vs 'yahoo_shape') or campaign type.
  msg:set_queue_options {
    -- All new deployments will automatically start with this restrictive shape.
    -- KumoMTA will automatically transition to the next shape in the sequence
    -- (`warming_phase_2`, then `standard_sending`) as the duration of each phase expires.
    shaping = 'warming_phase_1',
  }
end)


-- Start an ESMTP listener on the local loopback interface.
-- This is the secure entry point for emails injected by the Python sender application.
-- It only accepts connections from the local machine, preventing external access.
kumo.start_esmtp_listener {
  listen = '127.0.0.1:2525',
  relay_hosts = { '127.0.0.1' }, -- Only allow the local machine to relay mail.
}

kumo.log.info('KumoMTA policy loaded successfully.')