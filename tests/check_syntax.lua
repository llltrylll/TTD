local path = arg[1]
local f = assert(io.open(path, 'rb'))
local s = f:read('*a')
f:close()
local fn, err = load(s, '@' .. path)
if not fn then
  io.stderr:write('SYNTAX ERROR: ' .. tostring(err) .. '\n')
  os.exit(1)
end
print('SYNTAX OK: ' .. path)