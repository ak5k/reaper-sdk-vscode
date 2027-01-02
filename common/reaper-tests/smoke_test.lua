-- Checks that an extension has loaded in REAPER, for systems where its own tests don't run. The filter names what it has
-- to register, separated by commas: actions begin with "_", as in the Actions window, and the others are functions.
-- Example: --filter _MY_EXTENSION_HELLO,ShowConsoleMsg

local lines = {}
for name in (os.getenv("REAPER_TEST_FILTER") or ""):gmatch("[^,]+") do
  local is_action = name:sub(1, 1) == "_"
  local exists = is_action and reaper.NamedCommandLookup(name) ~= 0 or not is_action and reaper.APIExists(name)
  lines[#lines + 1] = exists and "PASS " .. name or ("FAIL %s: REAPER doesn't have this %s"):format(name, is_action and "action" or "function")
end
if #lines == 0 then lines[1] = "FAIL smoke_test: name the actions or functions with --filter" end

local file = assert(io.open(os.getenv("REAPER_TEST_RESULT"), "w"))
file:write(table.concat(lines, "\n") .. "\n")
file:close()
