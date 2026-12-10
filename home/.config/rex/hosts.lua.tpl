-- it exists. Do not put literal 1Password reference schemes in comments.

local i9 = "{{ op://Homelab/I9/tailnet_hostname }}"
local tailnet = i9:match("^[^.]+%.(.+)$")

rex.host{
  label = "i9",
  id = "host:4504905c-ed5f-4371-a2b8-13ada1bc846d",
  icon = "server.rack",
  endpoints = { "https://rex-i9." .. tailnet, "ssh://steven@" .. i9 },
}
