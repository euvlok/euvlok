---
name: forgejo
description: >-
  Remote Forgejo and Codeberg operations via the configured `forgejo` MCP server
  or `fj` CLI, covering repositories, issues, pull requests, reviews, Actions
  CI/logs, releases, wikis, labels, webhooks, branch protections, and MCP
  connectivity troubleshooting. Activate for remote Forgejo work (including
  Tenjin at `git.tenjin-dk.com` / `tenjin-dk.com`), not local-only Git or JJ
  operations.
---

# Forgejo

Use the configured `forgejo` MCP server for remote Forgejo operations. Verify
the target instance and inspect tool schemas before calling mutating tools.

## Instance & Tool Selection

- Resolve the instance, `owner`, and `repo` from the user's link or the local
  remote URL (`jj git remote list` / `git remote -v`).
- Do not assume the Git SSH hostname matches the web/API hostname: on Tenjin,
  Git SSH uses `tenjin-dk.com` (`git@tenjin-dk.com:owner/repo.git`) while
  HTTPS and API traffic use `https://git.tenjin-dk.com`.
- Confirm the active `forgejo` MCP server targets the intended instance before
  acting (`get_my_user_info` or `get_repo`). Never send Codeberg or third-party
  Forgejo requests to a server pointed at Tenjin; use a separate MCP server
  config, `fj -H <host>`, or direct HTTP for other instances.
- Use local `jj` (in JJ workspaces) or `git` for local diffs, history, commits,
  and working-tree changes.
- When `forgejo-mcp` lacks an operation, fall back to `fj` (pass
  `--style minimal` in non-interactive shells) or Forgejo's `/api/v1` REST API.
  Never assume GitHub API compatibility. Check `/api/swagger` or
  `/swagger.v1.json` only when the instance enables Swagger—Tenjin disables
  Swagger (`api.ENABLE_SWAGGER = false`) and query-string tokens
  (`DISABLE_QUERY_AUTH_TOKEN = true`), so authenticate REST calls with an
  `Authorization: token <token>` header and consult Forgejo API docs instead.

## Workflows & MCP Gotchas

### Pull Requests & Reviews

- Inspect PRs in bounded steps: `get_pull_request_by_index` ->
  `list_pull_request_files` -> `get_pull_request_diff` with `file_path` for
  targeted hunks instead of dumping full diffs on large PRs.
- General PR conversation comments use issue comment tools
  (`list_issue_comments`, `create_issue_comment`, `edit_issue_comment`); inline
  review comments use `list_pull_reviews` and `list_pull_review_comments`.
- `create_pull_review` takes `comments` as a JSON-encoded string
  (`[{"path":"...","body":"...","new_position":10}]`) and `state` in
  `APPROVED`, `REQUEST_CHANGES`, or `COMMENT`. Finalize pending reviews with
  `submit_pull_review`.
- `merge_pull_request` requires an explicit `style` (`merge`, `rebase`,
  `rebase-merge`, `squash`).

### Issues & Labels

- Prefer `list_repo_issues` when `owner` and `repo` are known. Use
  `search_issues` for cross-repo queries under one `owner`: it returns an
  envelope (`{issues, page, limit, count, has_next, total_count}`), uses OR
  semantics for comma-separated `labels`, and identifies each issue's repo only
  via `html_url`/`url`.
- Open or close issues with `issue_state_change`. In `update_issue`,
  `set_labels` replaces the entire label set; use `add_issue_labels` or
  `remove_issue_labels` for incremental changes.
- Label parameters accept names or numeric IDs, with names matched before IDs.
  Exclusive scoped labels (`exclusive=true`) require a `/` not at either end.
  `delete_repo_label` / `delete_org_label` refuse while in use unless
  `delete_mode=force`.

### CI, Actions & Commit Statuses

- Distinguish Actions workflow runs (`list_workflow_runs`, `get_workflow_run`,
  `list_action_run_jobs`, `get_action_job_logs`, `list_action_run_artifacts`)
  from commit statuses (`get_commit_statuses`, which requires a full
  40-character SHA).
- Do not confuse `run_number` with `run_id`: `list_workflow_runs` filters by
  `run_number` (the per-repo number in web URLs), whereas `get_workflow_run`,
  `list_action_run_jobs`, `list_action_run_artifacts`, `cancel_workflow_run`,
  and `delete_workflow_run` require `run_id` (the database ID returned by
  `list_workflow_runs`).
- `get_action_job_logs` returns a bounded byte window (default 32 KiB, max
  256 KiB). Omit `offset` first to read the tail of a failing job; walk
  backward with `previous_offset` / `previous_max_bytes` or forward with
  `next_offset`.
- `dispatch_workflow` expects `inputs` as a JSON-encoded string. Job, log,
  artifact, cancel, and delete workflow-run tools require Forgejo v16+ (and
  cancel/delete require Actions write scope).

### Remote Files, Releases, Wikis & Attachments

- Browse remote trees with `list_repo_contents` (`path=""` for root) or
  `get_repo_tree` (`recursive=true` for the full tree, subject to server caps).
  Bound reads with `get_file_content` `start_line` and `end_line`.
- Before `update_file`, `delete_file`, or `change_files` updates/deletes, call
  `get_file_content` with `with_metadata=true` to fetch the current blob `sha`
  (line ranges are ignored when `with_metadata=true`). Prefer `change_files`
  for atomic multi-file commits; supply exactly one of `content` or
  `content_base64`.
- Follow pagination (`page`, `limit`, `has_next`) for complete listings.
  `list_releases` filters `state` client-side after pagination, so a short page
  (`count < limit`) does not mean later pages have no matches.
- `list_wiki_pages`'s `total_count` is an upper bound of raw wiki tree entries.
  `create_wiki_page` overwrites existing titles, `update_wiki_page` is
  last-writer-wins, and follow-up wiki calls must pass the returned `page_name`
  verbatim instead of deriving it from `title`.
- `download_*_attachment` returns metadata and `browser_download_url` only when
  a file exceeds the inline cap; fetch that URL separately with the auth header.

## Safety & Mutating Operations

- Get explicit user approval before destructive, irreversible, or side-effecting
  remote actions: `delete_org`, `delete_release`, `delete_release_by_tag`,
  `delete_package`, `delete_workflow_run`, `delete_branch`,
  `delete_branch_protection`, `reset_issue_time`, `merge_pull_request`
  (especially `force_merge`), `test_repo_hook` (triggers a live HTTP delivery),
  and overwriting secrets via `create_or_update_*_action_secret`.
- Watch replace-versus-patch behavior: `edit_*` tools patch only supplied
  fields, while `set_repo_topics` (an empty string clears all topics),
  `update_issue` `set_labels` / `assignees`, and branch-protection
  `*_whitelist_usernames` replace the full list.

## Authentication & Connectivity

- When the host declares the `forgejo/tenjin_env` SOPS secret
  (`slop/mcp/default.nix`, `slop/mcp/servers.nix`), the `forgejo-mcp` wrapper
  loads `FORGEJO_URL` and `FORGEJO_ACCESS_TOKEN` from that file and validates
  that `FORGEJO_URL` is a full `http(s)://` URL. Otherwise the server reads its
  inherited environment.
- Never read or print the secret file or token value to troubleshoot auth.
- In OMP (`slop/hosts/ashuramaruzxc/workspace.nix`), `forgejo` uses
  `startup = "manual"` and `shutdown = "agent_end"`; start or connect it on
  demand before expecting its tools.
- Verify connectivity by checking MCP initialization and tool discovery, then
  calling a read-only tool (`get_forgejo_mcp_server_version`,
  `get_my_user_info`, or `get_repo`). Initialization alone does not prove API
  reachability or token access.
- Diagnose failures in order:
  1. If no `forgejo` tools appear, inspect the launcher and startup stderr
     (invalid `FORGEJO_URL`, missing SOPS secret, DNS, or TLS failures) before
     checking token scopes.
  2. For a missing secret, provision `forgejo/tenjin_env` through SOPS and
     activate the relevant Hjem configuration.
  3. For 401/403/404 responses after startup, check token scopes, repository
     visibility, and Forgejo feature flags or version requirements.

### macOS DNS

- Keep `GODEBUG=netdns=go` in the Darwin server config (`slop/mcp/servers.nix`).
  Go's native macOS resolver can stall during the initial API check before MCP
  initialization.
- On a startup timeout, confirm the client forwards `GODEBUG=netdns=go` to the
  launcher; increasing the timeout will not fix a stalled DNS lookup.
- Use `GODEBUG=netdns=2` to log which resolver Go selected without enabling
  HTTP debug logging.

## Maintaining Configuration

- Edit the skill source in `slop/skills/forgejo/SKILL.md` (and update
  `slop/skills/default.nix` if adding files under `slop/skills/forgejo/`). Hjem
  symlinks the installed skill from the Nix store; never edit `/nix/store`.
- After changing the launcher (`slop/mcp/servers.nix`), shared MCP config
  (`slop/mcp/default.nix`), or skill source, activate the relevant Hjem
  configuration and reconnect the MCP client.
- If you apply a tested fix directly to live client settings, mirror it into
  the Nix configuration so activation preserves the change.

## References

- [Forgejo MCP](https://git.b4mad.industries/agentic-forges/forgejo-mcp)
- [Forgejo API usage](https://forgejo.org/docs/latest/user/api/usage/)
