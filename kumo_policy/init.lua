-- kumo_policy/init.lua
-- This is the main KumoMTA policy file.

local kumo = require 'kumo'

-- Load our other policy files
require 'dkim'
require 'events'

-- Start a logging sink to see what's happening in the logs.
kumo.on('init', function()
  kumo.start_json_log_sink {
    type = 'stdout',
    format = 'json'
  }
end)

-- Define IP Warming and Rate Limiting Rules (Traffic Shaping)
-- This is a simple schedule. A real-world scenario would be more complex.
kumo.shaping.register {
  -- Phase 1: Very slow start for the first 3 days
  {
    name = 'warming_phase_1',
    interval = '1 hour',
    max_rate = 50, -- 50 emails per hour
    duration = '3 days',
  },
  -- Phase 2: Moderate increase for the next 7 days
  {
    name = 'warming_phase_2',
    interval = '1 hour',
    max_rate = 200, -- 200 emails per hour
    duration = '7 days',
  },
  -- Default: The standard sending rate after the warming period
  {
    name = 'standard_sending',
    interval = '1 minute',
    max_rate = 100, -- 100 emails per minute
  },
}

-- Apply the shaping rules to all traffic by default
kumo.on('get_queue_options', function(msg)
  -- A more advanced implementation could apply different shapes
  -- based on the recipient's domain (e.g., a 'gmail_shape' vs 'yahoo_shape')
  msg:set_queue_options {
    shaping = 'warming_phase_1', -- All new deployments start with this shape
  }
end)


-- Start ESMTP listener for local injection from our Python app
kumo.start_esmtp_listener {
  listen = '127.0.0.1:2525',
  relay_hosts = { '127.0.0.1' },
}

kumo.log.info('KumoMTA policy loaded successfully.')