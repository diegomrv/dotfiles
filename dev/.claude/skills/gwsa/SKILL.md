---
name: gwsa
description: Google Workspace from the terminal through Diego's local `gwsa` wrapper (Gmail, Google Calendar, Drive, Sheets, Docs, Slides, Tasks, People), which runs Google's official `gwscli` as the right account. Use whenever a task reads or writes email, calendar events, Drive files, spreadsheets or documents in Diego's personal or StrangePixels Google accounts, when a request mentions Gmail, Calendar, Drive, Sheets or Docs, or before calling `gwscli` or `gws` directly. Covers the invocation shape, account choice, Google's approval prompts, sign-in and footguns.
---

# Skill: gwsa

`gwscli` is Google's own Workspace CLI for agents. It holds one sign-in per OS user, so `gwsa` gives each Google account its own home folder and runs `gwscli` there. Every Google Workspace call from an agent goes through `gwsa`: never bare `gwscli` (it isn't signed in), and not the claude.ai Gmail / Calendar / Drive MCP tools unless Diego asks for them.

**Changed on 2027-01-01.** `gwsa` used to wrap `gws`. Old commands (`gmail users messages list --params '{...}'`) no longer work; if a doc still shows one, translate it with the examples below and fix the doc.

**`gwsa-rest` is the old tool and not for agents.** From 2027-02-01 Google requires AI agents to use `gwscli` or its MCP servers, and keeps the direct API for plain, non-AI scripts. Only such scripts call `gwsa-rest`, with the one exception below. Don't run it as a fallback, and don't hand work to a script to get around a prompt or a block.

## The work calendar (exception, Diego's choice on 2027-01-01)

Google refuses `gwsa work calendar` on Diego's own calendar: `one or more calendars are restricted by DLP or grounding policies`. It's probably on Google's side: others report it since 2026-12-06 on Workspaces with no restricting rule, and nothing in the Admin console explains it. So, for the `work` calendar only:

- **Until 2027-01-31:** use the old tool.

  ```bash
  gwsa-rest work calendar events list --params '{"calendarId":"primary","timeMin":"2027-01-04T00:00:00-06:00","timeMax":"2027-01-05T00:00:00-06:00","singleEvents":true,"orderBy":"startTime","timeZone":"America/Mexico_City"}'
  ```

- **From 2027-02-01:** never `gwsa-rest`. Use `gwsa` if it has opened up, else the claude.ai Google Calendar connector for `diego@strangepixels.co` (`list_events`, `list_calendars`). Tested 2027-01-01: same 9 events for the week as the old tool.

`tools/gwsa/calendar-check.sh` in mainframe tries `gwsa` every morning and puts a line on the finanzas dashboard when it opens, or on 2027-01-25 if it hasn't. "Re-test the work calendar" means: try `gwsa` again, search the web for the error text (start with github.com/openbot-hub/openbot/issues/27917 and github.com/esmworks/leafdesk/issues/114), then update this section, `references/sops/gwsa.md` and the briefing (`finanzas/brief.mts`) with whichever route won.

## Where it is

| | |
|---|---|
| Command | `gwsa` on PATH (`~/.local/bin/gwsa` → `~/projects/code/gwsa/gwsa`) |
| Accounts | `personal` = Diego's `@gmail.com`. `work` = `@strangepixels.co` |
| Sign-ins | `~/.config/gwsa/`. Never `cat` / `Read` anything in there: tokens in plain text |
| Machines | bahamut only. Diego had the old one removed from highwind and sisyphus on 2027-01-01, so don't set it up there unless he asks: run it on bahamut (`ssh bahamut`) |

**Default to `personal`.** Use `work` only when the context is clearly StrangePixels: `strangepixels.co` addresses, client or team email threads.

## Shape

```
gwsa <account> <service> <action> --flag value ...
gwsa accounts
gwsa whoami <account>                       # who is signed in, with which scopes
gwsa <account> <service> --help             # actions: gmail calendar drive sheets docs slides tasks people chat
gwsa <account> <service> <action> --help    # flags
gwsa <account> <service> <action> --schema  # what the output looks like
```

Output is JSON on stdout. Errors go to stderr with exit status 1.

## Common invocations

Gmail (`--query` takes normal Gmail search syntax):

```bash
gwsa personal gmail search_threads --query 'is:unread newer_than:1d' --pageSize 25
gwsa personal gmail search_threads --query 'label:Banks' --pageSize 50 --view THREAD_VIEW_IDS_ONLY   # next page: --pageToken
gwsa personal gmail get_thread --threadId <id>      # messages[]: id, sender, subject, date, plaintextBody, attachments
gwsa personal gmail get_message --messageId <id> --messageFormat FULL_CONTENT   # adds htmlBody
```

Calendar (the default calendar is the account's own):

```bash
gwsa personal calendar list_events --startTime 2027-01-04T00:00:00 --endTime 2027-01-05T00:00:00 --timeZone America/Mexico_City
gwsa personal calendar create_event --summary '...' --startTime 2027-01-04T10:00:00 --endTime 2027-01-04T11:00:00 --timeZone America/Mexico_City --notificationLevel NONE
```

Drive, Sheets, Docs:

```bash
gwsa work drive search_files --query "title contains 'report' and owner = 'me'" --pageSize 10 --excludeContentSnippets
gwsa work sheets get_values --spreadsheetId <id> --range 'Sheet1!A1:D20'    # .values
gwsa work docs read_doc --documentId <id>                                   # text in .content.tabs (only checked on one-tab docs)
# from --help, writing not tried yet: check the result
gwsa work drive create_file --title 'Report' --filePath report.xlsx --contentMimeType application/vnd.openxmlformats-officedocument.spreadsheetml.sheet   # should become a Google Sheet
```

A search or read that touches files owned by someone outside needs Diego's approval (next section). Adding `owner = 'me'` avoids it when his own files are enough.

## Google's approval prompts

Google asks a person to approve some actions: touching something shared or from outside, sharing, trashing and deleting. `gwsa` closes stdin when there's no terminal, so the call fails with `confirmation required via stdin` instead of hanging.

**The answer is Diego's, never yours.** Don't pipe one in. Open a Rex pane that runs the same command, and tell him exactly what to type, because the prompt shows friendly names but only accepts these:

- `ALLOW_ONCE`
- `ALLOW_TOOL_ALWAYS` (this action from now on, for 90 days), `ALLOW_RESOURCE_ALWAYS` (this one email or file)
- `DENY_ONCE`

**The "always" choices only show up in a terminal.** The error you get without one lists just `ALLOW_ONCE` and `DENY_ONCE`, so don't conclude from it that "always" isn't possible.

Approved with "always" on 2027-01-01, so they run unattended until about 2027-04-01:

- `personal calendar create_event`
- `work gmail search_threads` and `work gmail get_thread`, for mail from outside. `get_message` still asks, so read `work` mail with `get_thread`.

## Footguns

- **Don't mix stderr into stdout** (`2>&1 | jq`): errors are JSON too.
- **All-day events:** `--allDay`, and the end is EXCLUSIVE. July 10 is `--startTime 2027-07-10T00:00:00 --endTime 2027-07-11T00:00:00`.
- **`search_threads` shows 5 messages per thread at most** and 50 threads per page. `get_thread` has them all.
- **No attachment downloads.** `gwscli` only lists them (filename, type). Tell Diego what's missing.
- **`--messageFormat RAW`** (the original headers) is refused for messages with attachments.
- **Google says `The service is currently unavailable` now and then.** Retry once after a few seconds before reporting a failure.
- **Writes are real.** Sending mail, creating events and sharing files hit Diego's live accounts. Confirm before anything outward-facing or hard to undo, even when Google doesn't ask.

## Failure modes

- **`work` mail from outside StrangePixels** (clients, GitHub, anyone external): Google asks Diego to approve reading it, search previews included, unless he has picked "always" for that action (`search_threads`, `get_thread`, `get_message` each count separately). `--view THREAD_VIEW_IDS_ONLY` works without asking. It comes from the Workspace's "External data access" setting (Admin console > AI and agents > Agent access controls). `personal` doesn't have this.
- **`work` calendar: `one or more calendars are restricted by DLP or grounding policies`.** Known, see "The work calendar" above. Every call is refused, even for an empty hour. Diego checked the Admin console on 2027-01-01: Calendar is on in Workspace Intelligence, and no data protection rule mentions Calendar.
- **Signed out, expired or revoked:** Diego signs in again. From bahamut, `~/mainframe/tools/gwsa/signin.sh <account> <email> <his Mac>` opens the page on the Mac he's using. Run it in the background.
- **`gwscli is not on PATH`:** it's installed in `~/.local/bin` by Google's installer, and its docs are in `~/.gwscli/`.
- Report the actual error message. Apart from the work calendar, don't fall back to `gwsa-rest` or the claude.ai MCPs on your own.

## Inside mainframe

`bank-email-sweep` and `sure-import` build on this. Mainframe-specific rules, and what still runs on `gwsa-rest`, live in `~/mainframe/references/sops/gwsa.md`.
