-- SendPower SOTA Policy (KumoMTA)
-- This is the main entry point for our KumoMTA policy.

-- Start a logging sink to see what's happening in the logs.
kumo.on('init', function()
  kumo.start_json_log_sink {
    type = 'stdout',
    format = 'json'
  }
end)

-- Start an ESMTP listener on a local, non-privileged port.
-- Our Python application will inject mail into this port.
kumo.start_esmtp_listener {
  listen = '127.0.0.1:2525',
  -- IMPORTANT: Only allow connections from localhost for security.
  relay_hosts = { '127.0.0.1' },
}