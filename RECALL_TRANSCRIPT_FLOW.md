# Recall.ai Transcript Processing Flow

## Overview
This document explains how the Recall.ai bot transcript processing works in the application.

## Current Flow

### 1. **Bot Creation** (`Recall.Worker`)
- When a meeting is scheduled with notetaker enabled, `Recall.Worker` creates a Recall.ai bot
- Bot is scheduled to join the meeting X minutes before start time
- Bot joins the meeting and starts recording

### 2. **Polling Process** (`Recall.Poller`)
- After bot creation, a polling job is scheduled to check bot status every 180 seconds (3 minutes)
- The poller calls `Recall.poll_bot_status(bot_id)` to check:
  - If recordings exist
  - If transcript is ready
  - Current bot status
- All API calls and responses are logged for debugging

### 3. **Status Checking** (`Recall.poll_bot_status`)
The function checks the bot status in this order:

#### Step 1: Check for Recordings
- If `recordings` array exists and has items:
  - Get the first (most recent) recording
  - Check for `media_shortcuts.transcript` data

#### Step 2: Check Transcript Status
- If transcript data exists:
  - Check `transcript.status.code`:
    - `"done"` → Download and save transcript
    - `"processing"` → Reschedule poll (wait)
    - `nil` or other → Treat as processing (wait)

#### Step 3: Check Bot Status (if no recordings)
- If no recordings exist yet:
  - Check `status_changes` array for latest status:
    - `"left_call"` → Mark as completed
    - `"joining_call"`, `"in_waiting_room"`, `"in_call"` → Continue polling
    - `nil` or other → Continue polling

### 4. **Transcript Download** (`handle_transcript_ready`)
When transcript status is `"done"`:

1. **Check for existing transcript** - Prevent duplicates
2. **Download transcript** - Fetch JSON from S3 URL
3. **Parse transcript** - Extract text from JSON structure
   - **Structure**: Array of participant objects `[{"participant": {...}, "words": [...]}, ...]`
   - **Format**: Extracts participant name and words, formats as `"Participant Name: word1 word2 word3"`
   - **Output**: Multiple participants separated by double newlines
4. **Save to database** - Create transcript record
5. **Generate content** - Trigger follow-up email and social posts
6. **Update meeting** - Mark as completed

#### Transcript JSON Structure
The transcript JSON is an array where each element contains:
- `participant`: Object with `id`, `name`, `is_host`, `platform`, `email`
- `words`: Array of word objects with `text`, `start_timestamp`, `end_timestamp`

Example output format:
```
Syed Muhammad Bilal: hi hello how are you how are you big fans achieve milky milky milky milky
```

### 5. **Polling Rescheduling**
- If transcript is still processing or bot is recording:
  - Reschedule poll job in 180 seconds (3 minutes)
  - Continue until transcript is ready or max attempts reached

## Status Mapping

### Internal Status Values
- `"recording"` - Bot is in call, recording in progress
- `"processing"` - Transcript is being processed
- `"completed"` - Transcript downloaded and saved
- `"failed"` - Bot failed or error occurred

### Recall.ai Status Codes
- `"joining_call"` → `"recording"`
- `"in_waiting_room"` → `"recording"`
- `"in_call"` → `"recording"`
- `"left_call"` → `"completed"`
- Transcript `"processing"` → `"processing"`
- Transcript `"done"` → `"completed"` (after download)

## Error Handling

### Poller Error Handling
- **Unexpected status** → Reschedule poll (don't fail)
- **API errors** → Retry with exponential backoff (Oban handles this)
- **Max attempts reached** → Job fails, meeting status updated to "failed"

### Transcript Download Errors
- **Download fails** → Log error, return error (will retry)
- **Parse fails** → Log error, return error (will retry)
- **Save fails** → Log error, return error (will retry)

## Improvements Made

1. **Robust Status Mapping**
   - All Recall.ai status codes are mapped to internal statuses
   - Unknown statuses default to safe values (recording/processing)

2. **Better Error Handling**
   - Poller handles unexpected statuses gracefully
   - All errors are logged with context

3. **Duplicate Prevention**
   - Checks for existing transcript before downloading
   - Prevents duplicate downloads and saves

4. **Comprehensive Logging**
   - Every step is logged for debugging
   - Status transitions are tracked

5. **Flexible JSON Parsing**
   - Handles multiple transcript JSON formats
   - Falls back gracefully if structure is unexpected

## Flow Diagram

```
Meeting Created → Bot Scheduled → Bot Joins Call
                                          ↓
                                    Recording Starts
                                          ↓
                                    Poller Checks Status
                                          ↓
                    ┌─────────────────────┴─────────────────────┐
                    ↓                                           ↓
            No Recordings Yet                          Recordings Exist
                    ↓                                           ↓
            Check Bot Status                          Check Transcript Status
                    ↓                                           ↓
            Continue Polling                    ┌──────────────┴──────────────┐
                                                 ↓                             ↓
                                          Processing                      Done
                                                 ↓                             ↓
                                          Reschedule Poll              Download Transcript
                                                                              ↓
                                                                        Parse & Save
                                                                              ↓
                                                                        Generate Content
                                                                              ↓
                                                                        Mark Completed
```

## Configuration

- **Poll Interval**: 180 seconds (3 minutes)
- **Max Attempts**: 10 (30 minutes total polling time)
- **Queue**: `:recall` (dedicated queue for Recall.ai jobs)

## Logging

All API calls and responses are logged with the following information:

### API Call Logging (`Recall.Client.get_bot_status`)
- Bot ID being queried
- API URL
- Masked API key (first 11 chars + last 4 chars)
- Equivalent curl command for debugging
- Response status code
- Response structure summary (number of recordings, status changes)
- Transcript status and download URL availability
- Latest bot status from status_changes

### Polling Logging (`Recall.poll_bot_status`)
- Bot ID being polled
- Number of recordings found
- Recording ID being processed
- Transcript ID and status
- Status changes count and latest status
- Decision made (recording, processing, completed)

### Poller Logging (`Recall.Poller`)
- Bot ID and meeting ID being polled
- Final status determination
- Rescheduling decisions
- Error conditions

