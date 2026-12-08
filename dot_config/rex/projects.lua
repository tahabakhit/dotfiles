-- One Rex session per project: palette action "Project: <label>" switches to the
-- session with that label, creating it with a shell in the project's directory.
-- Projects come from ~/.config/rex/projects.tsv (label<TAB>path per line, # for
-- comments). That file is machine-local and never managed: write it by hand or
-- let another repo generate it. Without it there are no project actions.
local home = os.getenv("HOME")
local projects_file = (os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")) .. "/rex/projects.tsv"
local projects = {}
local fh = io.open(projects_file, "r")
if fh then
  for line in fh:lines() do
    local label, path = line:match("^([^#\t][^\t]*)\t([^\t]+)")
    if label then table.insert(projects, { label = label, path = path }) end
  end
  fh:close()
end

local shell = "com.superlogical.terminal.shell"

local function expand(path)
  return (path:gsub("^~", home))
end

local function find_session(label)
  local result, err = rex.call("session.list")
  if result == nil then error(err, 0) end
  for _, s in ipairs(result.sessions) do
    if s.label == label then return s.session_id end
  end
end

local function open(project)
  local id = find_session(project.label)
  if id == nil then
    local created, err = rex.call("session.create", {
      label = project.label,
      initial_windows = { {
        window_label = project.label,
        layout = rex.layout.block{ flavor = shell, options = { cwd = expand(project.path) } },
      } },
    })
    if created == nil then error(err, 0) end
    id = created.session_id
  end
  rex.client.queue("session.select", { session_id = id })
  return { session_id = id }
end

for _, project in ipairs(projects) do
  rex.action{
    name     = "project_" .. (project.label:gsub("[^%w]", "_")):lower(),
    title    = "Project: " .. project.label,
    category = "Projects",
    keywords = project.path,
    run      = function() return open(project) end,
  }
end
