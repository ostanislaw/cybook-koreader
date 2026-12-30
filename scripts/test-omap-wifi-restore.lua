-- Exercise the real Bookeen device profile without touching the host network.
local device_path = arg[1] or "omap3611/overlay/frontend/device/bookeen/device.lua"

local function same(actual, expected, what)
    assert(actual == expected, (what or "value") .. ": expected " .. tostring(expected)
        .. ", got " .. tostring(actual))
end

local function restore(options)
    local seen = { dhcp = 0, opens = 0, closes = 0, adds = 0, sleeps = 0, sets = {}, enables = {}, removes = {} }
    local client = {}
    function client:addNetwork()
        seen.adds = seen.adds + 1
        return options.add_fail and "FAIL" or tostring(seen.adds - 1)
    end
    function client:setNetwork(id, key, value)
        assert(tonumber(id), "invalid network ID sent to SET_NETWORK")
        table.insert(seen.sets, { key, value })
        if key == options.reject_key and (not options.reject_id or tonumber(id) == options.reject_id) then
            if options.transport_failure then return nil, "Timed out" end
            return "FAIL"
        end
        return "OK"
    end
    function client:enableNetworkByID(id)
        table.insert(seen.enables, tonumber(id))
        return options.enable_fail and "FAIL\n" or "OK\n"
    end
    function client:removeNetwork(id)
        table.insert(seen.removes, tonumber(id))
        return "OK"
    end
    function client:listNetworks()
        if options.list_fail then return nil, "Timed out" end
        return options.live_networks or {}
    end
    function client:close()
        seen.closes = seen.closes + 1
    end

    local generic = { extend = function(self, obj) return setmetatable(obj, { __index = self }) end }
    local modules = {
        ["device/generic/device"] = generic,
        ["ui/event"] = {},
        ["ffi/util"] = { usleep = function() seen.sleeps = seen.sleeps + 1 end },
        ["libs/libkoreader-lfs"] = { attributes = function(path, attr)
            same(path, "/var/run/wpa_supplicant/tiwlan0", "socket path")
            same(attr, "mode")
            if not options.no_socket then return "socket" end
        end },
        logger = { info = function() end, warn = function() end },
        ffi = { C = {} },
        ["ffi/linux_input_h"] = true,
        ["ffi/sha2"] = { bin_to_hex = function(text)
            return (text:gsub(".", function(c) return string.format("%02x", c:byte()) end))
        end },
        ["lj-wpaclient/wpaclient"] = { new = function(path)
            same(path, "/var/run/wpa_supplicant/tiwlan0", "client path")
            seen.opens = seen.opens + 1
            if not options.client_fail then return client end
        end },
    }
    local function file(text)
        return { read = function() return text end, write = function() return true end, close = function() end }
    end
    local env = setmetatable({
        require = function(name) return assert(modules[name], "unexpected module: " .. name) end,
        os = { execute = function(command)
            if command:match("^pidof ") then return options.already_running and 0 or 1 end
            if command:match("^/etc/init%.d/wlan start") then return 0 end
            if command:match("^/usr/sbin/wpa_supplicant ") then return options.start_failed and 1 or 0 end
            error("unexpected command: " .. command)
        end },
        io = {
            popen = function() return nil end,
            open = function(path)
                if path == "/proc/device" then return file("CYBOOK_ODYV3") end
                if path == "/tmp/wpa_supplicant.conf" then
                    if options.boot_config then return file("network={\n}\n") end
                    return nil
                end
                if path == "/tmp/koreader_wpa_supplicant.conf" then return file() end
                error("unexpected file: " .. path)
            end,
        },
    }, { __index = _G })
    local device = setfenv(assert(loadfile(device_path)), env)()
    local mgr = {
        setWirelessBackend = function(_, backend, config)
            same(backend, "wpa_supplicant")
            same(config.ctrl_interface, "/var/run/wpa_supplicant/tiwlan0")
        end,
        getAllSavedNetworks = function() return { data = options.saved or {} } end,
    }
    device:initNetworkManager(mgr)
    mgr.obtainIP = function() seen.dhcp = seen.dhcp + 1 end
    mgr:restoreWifiAsync()
    return seen
end

local tests = {
    { "missing control socket suppresses DHCP", function()
        local s = restore{ no_socket = true, boot_config = true }
        same(s.dhcp, 0, "DHCP calls"); same(s.opens, 0)
    end },
    { "supplicant start failure does not wait or start DHCP", function()
        local s = restore{ start_failed = true, no_socket = true }
        same(s.dhcp, 0, "DHCP calls"); same(s.sleeps, 0)
    end },
    { "boot-managed network can still start DHCP", function()
        local s = restore{ boot_config = true, already_running = true,
            live_networks = { { id = "0", flags = "[CURRENT]" } } }
        same(s.dhcp, 1, "DHCP calls"); same(s.adds, 0); same(s.closes, 1)
    end },
    { "boot config does not bypass unusable control client", function()
        local s = restore{ boot_config = true, client_fail = true }
        same(s.dhcp, 0); same(s.opens, 1); same(s.adds, 0)
    end },
    { "boot config does not conceal failure to query live networks", function()
        local s = restore{ boot_config = true, list_fail = true }
        same(s.dhcp, 0); same(s.adds, 0); same(s.closes, 1)
    end },
    { "boot config with no live network suppresses DHCP", function()
        local s = restore{ boot_config = true }
        same(s.dhcp, 0); same(s.adds, 0); same(s.closes, 1)
    end },
    { "boot config with only disabled live networks suppresses DHCP", function()
        local s = restore{ boot_config = true,
            live_networks = { { id = "0", flags = "[DISABLED]" }, { id = "1", flags = "[TEMP-DISABLED]" } } }
        same(s.dhcp, 0); same(s.adds, 0); same(s.closes, 1)
    end },
    { "unreachable control client suppresses DHCP", function()
        local s = restore{ client_fail = true, saved = { Example = {} } }
        same(s.dhcp, 0, "DHCP calls"); same(s.opens, 1)
    end },
    { "no saved network suppresses DHCP", function()
        local s = restore{}
        same(s.dhcp, 0, "DHCP calls"); same(s.opens, s.closes)
    end },
    { "ADD_NETWORK FAIL is not treated as an ID", function()
        local s = restore{ add_fail = true, saved = { Example = {} } }
        same(s.dhcp, 0); same(#s.sets, 0); same(s.closes, 1)
    end },
    { "SSID rejection removes the partial entry", function()
        local s = restore{ reject_key = "ssid", saved = { Example = {} } }
        same(s.dhcp, 0); same(#s.sets, 1); same(s.removes[1], 0); same(#s.enables, 0); same(s.closes, 1)
    end },
    { "credential transport error removes the partial entry", function()
        local s = restore{ reject_key = "psk", transport_failure = true,
            saved = { Example = { psk = string.rep("0", 64) } } }
        same(s.dhcp, 0); same(s.removes[1], 0); same(#s.enables, 0); same(s.closes, 1)
    end },
    { "enable failure removes the partial entry", function()
        local s = restore{ enable_fail = true, saved = { Example = {} } }
        same(s.dhcp, 0); same(s.enables[1], 0); same(s.removes[1], 0); same(s.closes, 1)
    end },
    { "one successful network is enough despite a rejected entry", function()
        local s = restore{ reject_key = "ssid", reject_id = 0,
            saved = { Example = {}, Other = { psk = string.rep("0", 64) } } }
        same(s.dhcp, 1); same(s.removes[1], 0); same(s.enables[1], 1); same(s.closes, 1)
    end },
    { "saved password and SSID are replayed in the existing format", function()
        local s = restore{ saved = { Example = { password = "samplepass" } } }
        same(s.dhcp, 1); same(s.sets[1][2], "4578616d706c65"); same(s.sets[2][2], '"samplepass"')
        same(s.closes, 1)
    end },
}

local failures = 0
for _, test in ipairs(tests) do
    local ok, err = pcall(test[2])
    if not ok then failures = failures + 1 end
    print((ok and "PASS " or "FAIL ") .. test[1] .. (ok and "" or ": " .. tostring(err)))
end
print((#tests - failures) .. "/" .. #tests .. " Wi-Fi restore tests passed")
os.exit(failures == 0 and 0 or 1)
