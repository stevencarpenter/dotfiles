-- ~/.config/rex/hosts.lua: the Rex servers this Mac connects to.
--
-- dfm renders this template from 1Password for the personal identity, so tailnet
-- names stay out of the public repository. init.lua loads the rendered file when
-- it exists. Do not put literal 1Password reference schemes in comments.

-- i9: the home lab server. Its MagicDNS name is the same field the SSH fragment uses.
local i9 = "{{ op://Homelab/I9/tailnet_hostname }}"
local tailnet = i9:match("^[^.]+%.(.+)$")

-- Endpoints are tried in order: the Rex built-in Tailscale node first, then SSH
-- through the i9 entry of ~/.ssh/config, which reaches i9's Rex server when its
-- Tailscale node is down. A host the app stored with the same id would hide this one,
-- so this id is not the one Add Remote Host gave rex-i9.
rex.host{
  label = "i9",
  id = "host:4504905c-ed5f-4371-a2b8-13ada1bc846d",
  icon = "server.rack",
  endpoints = { "https://rex-i9." .. tailnet, "ssh://steven@" .. i9 },
}
