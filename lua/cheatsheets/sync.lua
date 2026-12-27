return function(path)
  local dir, name = path:match("^(.+)/([^/]+)$")
  local info = rex.fs.stat(path)
  if not dir or not info or info.size == 0 then
    return { error = "Missing or empty prompts file" }
  end
  local function git(...)
    local result, err = rex.exec({ "git", "-C", dir, "--literal-pathspecs", ... })
    return result or { ok = false, stderr = tostring(err or "Could not run Git") }
  end
  local function failure(result)
    return { error = result.stderr ~= "" and result.stderr or "Git sync failed" }
  end
  if git("rev-parse", "-q", "--verify", "MERGE_HEAD").ok then
    return { error = "Finish the current merge first" }
  end
  local upstream = git("rev-parse", "@{u}")
  if not upstream.ok then
    return failure(upstream)
  end
  local fetch = git("fetch")
  if not fetch.ok then
    return failure(fetch)
  end
  local add = git("add", "--", name)
  if not add.ok then
    return failure(add)
  end
  local diff = git("diff", "--cached", "--quiet", "--", name)
  if diff.code == 1 then
    local commit = git("commit", "-m", "rex: update prompts", "--", name)
    if not commit.ok then
      return failure(commit)
    end
  elseif not diff.ok then
    return failure(diff)
  end
  local merge = git("-c", "merge.conflictStyle=diff3", "merge", "--no-edit", "@{u}")
  if not merge.ok then
    if git("rev-parse", "-q", "--verify", "MERGE_HEAD").ok then
      git("merge", "--abort")
    end
    return failure(merge)
  end
  local push = git("push")
  if not push.ok then
    return failure(push)
  end
  return { synced = true }
end
