polltimer = Timer.New()

-- Takes an HH:MM:SS time string and adds the given hour/min/sec offsets,
-- returning the adjusted time as a new HH:MM:SS string.
function AdjustTime(pretime, hoursadjust, minsadjust, secsadjust)
  local oldhours, oldmins, oldsecs = pretime:match("([^:]*):([^:]*):(.*)")
  if not oldhours then return pretime end
  local now = os.date("*t", os.time())
  return os.date("%H:%M:%S", os.time({
    year = now.year, month = now.month, day = now.day,
    hour = tonumber(oldhours) + (tonumber(hoursadjust) or 0),
    min  = tonumber(oldmins)  + (tonumber(minsadjust) or 0),
    sec  = tonumber(oldsecs)  + (tonumber(secsadjust) or 0)
  }))
end

-- Parses a MM:SS duration string and returns the total seconds as a
-- negative value (used to compute a time *before* the service start).
function ParseMMSS(mmss)
  local mins, secs = mmss:match("([^:]*):([^:]*)")
  mins = tonumber(mins)
  secs = tonumber(secs)
  if mins and secs then
    return -(mins * 60 + secs)
  end
  return 0
end

-- Recomputes Shade, QLab, and PreService Video times for every service row
-- by applying their respective offsets to the service start time.
function SyncTimes(calledControl)
  for i, v in ipairs(Controls['Service_Day']) do
    if Controls['Service_Time'][i].String ~= '' then
      Controls['Shade_Time'][i].String = AdjustTime(
        Controls['Service_Time'][i].String, 0, 0, Controls['Shade_Offset'].String
      )
      Controls['QLab_Time'][i].String = AdjustTime(
        Controls['Service_Time'][i].String, 0, 0, Controls['QLab_Offset'].String
      )
      Controls['PreService_Video_Time'][i].String = AdjustTime(
        Controls['Service_Time'][i].String, 0, 0, ParseMMSS(Controls['PreService_Video_Duration'].String)
      )
    else
      Controls['Shade_Time'][i].String = ''
      Controls['QLab_Time'][i].String = ''
      Controls['PreService_Video_Time'][i].String = ''
    end
  end
end

-- Runs every second: compares current day/time against all service rows
-- and fires momentary toggle outputs when a match is found.
polltimer.EventHandler = function()
  local currentDay  = Controls['Day'].String
  local currentTime = Controls['Time'].String

  -- Reset all outputs before scanning
  for i, v in ipairs(Controls['Service_Indicator']) do
    v.Value = false
  end
  Controls['Service_Toggle'].Value = false
  Controls['Shade_Toggle'].Value   = false
  Controls['QLab_Toggle'].Value              = false
  Controls['PreService_Video_Toggle'].Value  = false

  -- Single pass over all configured service rows
  for i, v in ipairs(Controls['Service_Day']) do
    if currentDay == v.String then
      if currentTime == Controls['Service_Time'][i].String then
        Controls['Service_Indicator'][i].Value = true
        Controls['Service_Toggle'].Value = true
      end
      if currentTime == Controls['Shade_Time'][i].String then
        Controls['Shade_Toggle'].Value = true
      end
      if currentTime == Controls['QLab_Time'][i].String then
        Controls['QLab_Toggle'].Value = true
      end
      if currentTime == Controls['PreService_Video_Time'][i].String then
        Controls['PreService_Video_Toggle'].Value = true
      end
    end
  end
end

-- Populate day combo boxes
local days = {"", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"}
for i, v in ipairs(Controls['Service_Day']) do
  v.Choices = days
end

-- Service_Add buttons: adjust service time, then sync shade/QLab
for i, v in ipairs(Controls['Service_Add']) do
  v.EventHandler = function()
    if Controls['Service_Time'][i].String ~= '' then
      Controls['Service_Time'][i].String = AdjustTime(
        Controls['Service_Time'][i].String, 0, Controls['Service_Add_Time'].String, 0
      )
      SyncTimes()
    end
  end
end

-- When offsets/duration change, sync times
Controls['Shade_Offset'].EventHandler          = SyncTimes
Controls['QLab_Offset'].EventHandler           = SyncTimes
Controls['PreService_Video_Duration'].EventHandler = SyncTimes

-- When service times change, sync times
for i, v in ipairs(Controls['Service_Time']) do
  v.EventHandler = SyncTimes
end

-- Sync calculated times on startup (restores state from persisted values)
SyncTimes()

-- Start the poll timer (1-second interval)
polltimer:Start(1)
