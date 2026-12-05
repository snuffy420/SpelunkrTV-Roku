sub init()
    m.top.functionName = "loadSpelunkrGuide"
end sub

sub loadSpelunkrGuide()
    publishCharWidths()
    base = "https://data.spelunkr.tv/"
    m.top.status = "Loading live lineup..."
    lineup = spelunkrJson(base + "lineup.json")
    if type(lineup) <> "roAssociativeArray"
        m.top.status = "Could not load the live lineup. Press Options to retry."
        m.top.complete = true
        return
    end if
    if type(lineup.channels) <> "roArray"
        m.top.status = "Could not load the live lineup. Press Options to retry."
        m.top.complete = true
        return
    end if

    nowSec = CreateObject("roDateTime").AsSeconds()
    output = []
    ' Keep the guide aligned with the public directory. The upstream lineup
    ' also contains internal/test feeds that are intentionally not listed there.
    for each channel in lineup.channels
        dial = spelunkrText(channel.dial)
        ' Robot Roll Call launched after the source list was published; its official
        ' dial is 205, while lineup.json currently omits the dial field for it.
        if channel.id = "robot-roll-call" and dial = "" then dial = "205"
        if Len(dial) = 1 then dial = "0" + dial
        ' Keep the official logo pixel rows for the background LogoTask. The
        ' resulting PNGs are cached locally; pixel art is never drawn on the UI thread.
        ' The directory screen mirrors spelunkr.tv/directory: the REWIND tag comes
        ' from family, and "N TAPES · N HRS" from stats (hours rounded, as the site does).
        statsText = ""
        if type(channel.stats) = "roAssociativeArray"
            hoursRounded = Int(spelunkrWhole(channel.stats.videoSeconds) / 3600 + 0.5)
            statsText = spelunkrWhole(channel.stats.items).ToStr() + " TAPES · " + hoursRounded.ToStr() + " HRS"
        end if
        familyText = ""
        if LCase(spelunkrText(channel.family)) = "rewind" then familyText = "REWIND"
        logo = invalid
        if type(channel.logomark) = "roAssociativeArray"
            if type(channel.logomark.rows) = "roArray"
                ' The website's directory SVG renderer uses only primaryColor
                ' plus its fixed token palette. Do not apply the feed's separate
                ' saturation/lightness fields; those are not used for these marks.
                logo = {rows: channel.logomark.rows, color: spelunkrText(channel.color)}
            end if
        end if
        output.Push({id: channel.id, name: channel.name, description: spelunkrText(channel.description), family: familyText, stats: statsText, dial: dial, color: channel.color, logoData: logo, logoUri: "", schedule: spelunkrCurrentVersion(channel.versions, nowSec), timeline: [], timelineLoaded: false, timelineEndSec: 0, nowIndex: 0, now: invalid, next: invalid, elapsed: 0, descriptions: {}})
    end for
    ' Upstream appended the new 205 entry after channel 600. Keep every surface
    ' (guide, directory, quick list and schedules) in dial order.
    for i = 0 to output.Count() - 2
        for j = i + 1 to output.Count() - 1
            if Val(output[j].dial) < Val(output[i].dial)
                swap = output[i]
                output[i] = output[j]
                output[j] = swap
            end if
        end for
    end for
    m.top.subtitlesPath = spelunkrText(lineup.subtitles)
    m.top.channels = output
    m.top.status = "Live lineup · " + output.Count().ToStr() + " channels"
    m.top.complete = true
end sub

' Font metrics are only available off the render thread, so the scene gets a
' table of character widths in the system font at size 22, keyed by code point.
sub publishCharWidths()
    try
        font = CreateObject("roFontRegistry").GetDefaultFont(22, false, false)
        if font = invalid then return
        widths = {}
        codes = [183, 233, 8211, 8212, 8216, 8217, 8220, 8221, 8230]
        for code = 32 to 126
            codes.Push(code)
        end for
        for each code in codes
            widths[code.ToStr()] = font.GetOneLineWidth(Chr(code), 1000)
        end for
        m.top.charWidths = widths
    catch problem
        print "Character widths unavailable: "; problem.message
    end try
end sub

function spelunkrIsDirectoryChannel(channelId as Dynamic, directoryIds as Object) as Boolean
    if type(channelId) <> "String" and type(channelId) <> "roString" then return false
    for each directoryId in directoryIds
        if channelId = directoryId then return true
    end for
    return false
end function

' One long-lived worker replaces a new Task per page. A burst of page jumps now
' reorders a single queue instead of stacking threads, downloads and JSON parses.
sub runScheduleWorker()
    m.base = "https://data.spelunkr.tv/"
    m.port = CreateObject("roMessagePort")
    m.queue = []
    m.inFlight = {}
    m.platforms = {}
    m.elapsedTimer = CreateObject("roTimespan")
    m.nextBackgroundMs = 0
    m.loadedCount = 0
    m.cachedCount = 0
    m.outbox = []
    ' Subtitles: Spelunkr's index of subtitled tapes, matched to programs as
    ' their listings are sent (workerAnnotateSubs).
    m.subIndex = {}
    m.subIndex.SetModeCaseSensitive()
    m.subPath = ""
    m.subKeyRegex = CreateObject("roRegex", "[^A-Za-z0-9]+", "")
    workerLoadSubtitleIndex(m.top.subtitlesPath)
    ' Heartbeat, as agreed with the Spelunkr devs for TV apps: live.json once a
    ' minute; the lineup is fetched again only when its version sum changes.
    m.nextLiveMs = 60000
    m.liveKey = ""
    m.liveTransfer = invalid
    m.lastVersionSum = invalid
    m.top.ObserveField("scheduleQueue", m.port)
    m.top.ObserveField("cueRequest", m.port)
    ' The scene may have queued its first request before this thread got here.
    workerReplaceQueue(m.top.scheduleQueue)
    ' Likewise a weather request sent while this thread was starting.
    early = m.top.cueRequest
    if type(early) = "roAssociativeArray"
        if early.kind = "weather" then workerWeather(early)
    end if
    ' One bad request must never end listing updates for the whole app, so each
    ' turn of the loop catches and logs its own errors.
    while true
        try
            workerStartRequests()
            workerHeartbeat()
            message = Wait(250, m.port)
            if type(message) = "roSGNodeEvent"
                if message.GetField() = "cueRequest"
                    request = message.GetData()
                    if type(request) = "roAssociativeArray"
                        if request.kind = "weather" then workerWeather(request) else m.queue.Unshift(request)
                    end if
                else
                    workerReplaceQueue(message.GetData())
                end if
            else if type(message) = "roUrlEvent"
                workerHandleResponse(message)
            end if
            workerExpireRequests()
            workerFlush()
        catch problem
            print "Listings worker error: "; problem.message
            ' Drop the request that failed so the queue keeps moving.
            if m.queue.Count() > 0 then m.queue.Shift()
        end try
    end while
end sub

sub workerReplaceQueue(entries as Dynamic)
    if type(entries) <> "roArray" then return
    ' Drop downloads the user has moved away from so the new page goes first.
    for each key in m.inFlight.Keys()
        keep = m.inFlight[key].entry.kind <> "manifest"
        if not keep
            running = m.inFlight[key].entry
            for each entry in entries
                if entry.priority and entry.id = running.id
                    requestedEnd = 0
                    runningEnd = 0
                    if entry.untilSec <> invalid then requestedEnd = entry.untilSec
                    if running.untilSec <> invalid then runningEnd = running.untilSec
                    if runningEnd >= requestedEnd then keep = true
                    exit for
                end if
            end for
        end if
        if not keep
            m.inFlight[key].transfer.AsyncCancel()
            m.inFlight.Delete(key)
        end if
    end for
    ' Descriptions and server lookups already waiting stay queued: they are not
    ' part of the request.
    waitingDetails = []
    for each entry in m.queue
        if entry.kind <> "manifest" then waitingDetails.Push(entry)
    end for
    m.queue = []
    for each entry in entries
        if not workerIsInFlight(entry.id, entry.kind) and not workerIsQueued(entry.id, entry.kind) then m.queue.Push(entry)
    end for
    for each entry in waitingDetails
        if not workerIsInFlight(entry.id, entry.kind) and not workerIsQueued(entry.id, entry.kind) then m.queue.Push(entry)
    end for
end sub

function workerIsInFlight(channelId as String, kind as String) as Boolean
    for each key in m.inFlight
        request = m.inFlight[key]
        if request.entry.kind = kind and request.entry.id = channelId then return true
    end for
    return false
end function

function workerIsQueued(channelId as String, kind as String) as Boolean
    for each entry in m.queue
        if entry.kind = kind and entry.id = channelId then return true
    end for
    return false
end function

sub workerStartRequests()
    while m.queue.Count() > 0
        entry = m.queue[0]
        ' Listings already built on an earlier launch need no network at all.
        ' The request comes off the queue first: answering it from the cache
        ' queues more work (descriptions, server lookups) at the front, and
        ' removing it afterwards took one of those instead, so the request was
        ' answered again and again and nothing ever reached the screen.
        if entry.kind = "manifest" or entry.kind = "details" or entry.kind = "cues"
            m.queue.Shift()
            if entry.kind = "manifest"
                hit = workerUseCachedSchedule(entry)
            else if entry.kind = "details"
                hit = workerUseCachedDetails(entry)
            else
                hit = workerUseCachedCues(entry)
            end if
            if hit then continue while
            m.queue.Unshift(entry)
        end if
        ' Downloads overlap with building the previous channel's listings; the
        ' background still leaves room for the video and the remote.
        limit = 2
        if entry.priority then limit = 4
        if m.inFlight.Count() >= limit then return
        if not entry.priority and m.elapsedTimer.TotalMilliseconds() < m.nextBackgroundMs then return
        m.queue.Shift()
        url = entry.manifest
        if Left(url, 8) <> "https://" then url = m.base + url
        transfer = spelunkrTransfer(url)
        transfer.SetMessagePort(m.port)
        if transfer.AsyncGetToString()
            m.inFlight[transfer.GetIdentity().ToStr()] = {transfer: transfer, entry: entry, startedMs: m.elapsedTimer.TotalMilliseconds()}
        else if entry.kind = "day"
            workerEmit({dayFor: entry.id, ok: false, events: []})
        else
            workerEmit({id: entry.id, ok: false})
        end if
    end while
end sub

sub workerHandleResponse(event as Object)
    key = event.GetSourceIdentity().ToStr()
    if key = m.liveKey
        workerHandleLive(event)
        return
    end if
    if not m.inFlight.DoesExist(key) then return
    entry = m.inFlight[key].entry
    m.inFlight.Delete(key)
    succeeded = event.GetInt() = 1 and event.GetResponseCode() >= 200 and event.GetResponseCode() < 300
    if entry.kind = "details"
        if succeeded
            text = event.GetString()
            workerPublishDescriptions(entry, ParseJson(text))
            WriteAsciiFile(workerCachePath("details", entry.manifest), text)
        end if
    else if entry.kind = "resolve"
        if succeeded then workerResolveStep(entry, ParseJson(event.GetString()))
    else if entry.kind = "cues"
        if succeeded
            text = event.GetString()
            if workerPublishCues(entry, ParseJson(text)) then WriteAsciiFile(workerCachePath("cues", entry.manifest), text)
        end if
    else
        result = invalid
        if succeeded
            manifest = ParseJson(event.GetString())
            if type(manifest) = "roAssociativeArray"
                if type(manifest.items) = "roArray"
                    now = CreateObject("roDateTime")
                    nowSec = now.AsSeconds()
                    now.ToLocalTime()
                    hourStartSec = nowSec - now.GetMinutes() * 60 - now.GetSeconds()
                    windowEndSec = hourStartSec + 21600
                    if entry.untilSec <> invalid and entry.untilSec > windowEndSec then windowEndSec = entry.untilSec
                    ' From an hour before this hour: the guide shows half an hour of
                    ' past and can draw programs already in progress at the left edge.
                    windowStartSec = hourStartSec - 3600
                    ' A delayed viewer needs listings from before this hour (up to a day).
                    if entry.fromSec <> invalid
                        if entry.fromSec < windowStartSec and entry.fromSec > nowSec - 90000 then windowStartSec = entry.fromSec
                    end if
                    ' A channel's schedule page: what is on now and the next 24 hours.
                    ' Its own result, so the guide's listings stay as they are.
                    if entry.kind = "day"
                        windowStartSec = nowSec - 14400
                        windowEndSec = nowSec + 86400
                    end if
                    result = workerBuildSchedule(manifest, entry, nowSec, windowStartSec, windowEndSec)
                end if
            end if
        end if
        if entry.kind = "day"
            if result = invalid then result = {ok: false, events: []}
            workerEmit({dayFor: entry.id, ok: result.ok = true, events: result.events})
            if result.ok = true then workerQueueDetails(entry, result.events)
            m.nextBackgroundMs = m.elapsedTimer.TotalMilliseconds() + 150
            return
        end if
        if result = invalid then result = {id: entry.id, ok: false}
        workerEmit(result)
        if result.ok
            if entry.fromSec = invalid then workerSaveSchedule(entry, result, windowStartSec, windowEndSec)
            workerQueueDetails(entry, result.events)
            workerQueueResolves(entry, result.events)
            workerCountLoaded(false)
        end if
    end if
    m.nextBackgroundMs = m.elapsedTimer.TotalMilliseconds() + 150
end sub

' Results go to the scene in one batch per pass of the worker loop. Setting a
' field many times in a row from this thread loses all but the last value on
' the render thread, which is how 34 of 35 cached channels went missing.
sub workerEmit(result as Object)
    if result.events <> invalid then workerAnnotateSubs(result.events)
    m.outbox.Push(result)
end sub

sub workerFlush()
    if m.outbox.Count() = 0 then return
    ' Batches at least 100 ms apart, so two in quick succession cannot merge
    ' either; what waits goes in the next pass (the loop wakes every 250 ms).
    nowMs = m.elapsedTimer.TotalMilliseconds()
    if m.lastFlushMs <> invalid
        if nowMs - m.lastFlushMs < 100 then return
    end if
    m.lastFlushMs = nowMs
    m.top.scheduleBatch = m.outbox
    m.outbox = []
end sub

' ---- Listings cache ------------------------------------------------------------
' Built listings are kept in cachefs: per channel, the schedule version they
' came from and the window they cover. A relaunch within about an hour and a
' half reuses them with no download, parse or broadcast replay. Program
' descriptions are kept by their versioned file name.

function workerCachePath(kind as String, key as Dynamic) as String
    if type(key) <> "String" and type(key) <> "roString" then return "cachefs:/spelunkr-none.json"
    safe = key.Replace("/", "_").Replace(":", "_")
    return "cachefs:/spelunkr-" + kind + "-" + safe + ".json"
end function

' Reads a cache file, or "" when there is none (checked first, so a miss does
' not print a firmware error for every channel).
function workerReadCache(path as String) as String
    if m.fileSystem = invalid then m.fileSystem = CreateObject("roFileSystem")
    if not m.fileSystem.Exists(path) then return ""
    return ReadAsciiFile(path)
end function

function workerUseCachedSchedule(entry as Object) as Boolean
    if entry.fromSec <> invalid then return false
    text = workerReadCache(workerCachePath("sched", entry.id))
    if text = "" then return false
    cached = ParseJson(text)
    if type(cached) <> "roAssociativeArray" then return false
    if cached.version <> entry.version or cached.epochSec <> entry.epochSec or cached.startIndex <> entry.startIndex then return false
    now = CreateObject("roDateTime")
    nowSec = now.AsSeconds()
    now.ToLocalTime()
    hourStartSec = nowSec - now.GetMinutes() * 60 - now.GetSeconds()
    ' Must cover the half hour of past on screen and the requested future horizon.
    if cached.windowStartSec > nowSec - 2400 or cached.windowEndSec < hourStartSec + 16200 then return false
    if entry.untilSec <> invalid and cached.windowEndSec < entry.untilSec then return false
    result = cached.result
    if type(result) <> "roAssociativeArray" or type(result.events) <> "roArray" then return false
    workerEmit(result)
    workerQueueDetails(entry, result.events)
    workerQueueResolves(entry, result.events)
    workerCountLoaded(true)
    ' Shown from cache at once, then rebuilt from the live data in the
    ' background, which also saves a fresh copy for next time.
    ' Once per channel per launch; after that, the hourly updates rebuild it
    ' whenever the cached window runs short.
    if m.refreshQueued = invalid then m.refreshQueued = {}
    if not m.refreshQueued.DoesExist(entry.id)
        m.refreshQueued[entry.id] = true
        refresh = {}
        refresh.Append(entry)
        refresh.kind = "refresh"
        refresh.priority = false
        m.queue.Push(refresh)
    end if
    return true
end function

sub workerSaveSchedule(entry as Object, result as Object, windowStartSec as Integer, windowEndSec as Integer)
    cached = {version: entry.version, epochSec: entry.epochSec, startIndex: entry.startIndex, windowStartSec: windowStartSec, windowEndSec: windowEndSec, result: result}
    WriteAsciiFile(workerCachePath("sched", entry.id), FormatJson(cached))
end sub

function workerUseCachedDetails(entry as Object) as Boolean
    text = workerReadCache(workerCachePath("details", entry.manifest))
    if text = "" then return false
    details = ParseJson(text)
    if type(details) <> "roAssociativeArray" then return false
    workerPublishDescriptions(entry, details)
    return true
end function

' One line in the log once every channel has listings, to measure load time.
sub workerCountLoaded(fromCache as Boolean)
    m.loadedCount = m.loadedCount + 1
    if fromCache then m.cachedCount = m.cachedCount + 1
    if m.loadedCount = m.top.channelCount
        print "All listings loaded: "; m.loadedCount; " channels in "; m.elapsedTimer.TotalMilliseconds(); " ms ("; m.cachedCount; " from cache)"
    end if
end sub

' ---- Heartbeat and lineup updates ----------------------------------------------

sub workerHeartbeat()
    if m.elapsedTimer.TotalMilliseconds() < m.nextLiveMs then return
    m.nextLiveMs = m.elapsedTimer.TotalMilliseconds() + 60000
    if m.liveTransfer <> invalid then m.liveTransfer.AsyncCancel()
    m.liveTransfer = spelunkrTransfer(m.base + "live.json")
    m.liveTransfer.SetMessagePort(m.port)
    if m.liveTransfer.AsyncGetToString()
        m.liveKey = m.liveTransfer.GetIdentity().ToStr()
    else
        m.liveTransfer = invalid
        m.liveKey = ""
    end if
end sub

sub workerHandleLive(event as Object)
    m.liveTransfer = invalid
    m.liveKey = ""
    if event.GetInt() <> 1 or event.GetResponseCode() <> 200 then return
    live = ParseJson(event.GetString())
    if type(live) <> "roAssociativeArray" then return
    if live.publicVersionSum = invalid then return
    total = spelunkrWhole(live.publicVersionSum)
    if m.lastVersionSum = invalid
        m.lastVersionSum = total
    else if total <> m.lastVersionSum
        m.lastVersionSum = total
        workerRefreshLineup()
    end if
end sub

' A channel published a new schedule: fetch the lineup once and send each
' channel's current version; the scene rebuilds the ones that changed.
sub workerRefreshLineup()
    lineup = spelunkrJson(m.base + "lineup.json")
    if type(lineup) <> "roAssociativeArray" then return
    if type(lineup.channels) <> "roArray" then return
    workerLoadSubtitleIndex(spelunkrText(lineup.subtitles))
    nowSec = CreateObject("roDateTime").AsSeconds()
    updates = []
    for each channel in lineup.channels
        updates.Push({id: channel.id, schedule: spelunkrCurrentVersion(channel.versions, nowSec)})
    end for
    print "Spelunkr published an update; checking "; updates.Count(); " channels"
    workerEmit({id: "", lineupUpdate: updates})
end sub

' ---- Subtitles -------------------------------------------------------------------
' Spelunkr subtitles a set of tapes (today English for the Japanese channels).
' The index maps a tape key to its cue file: the archive id alone, or the id
' and the file's name without extension, with other characters turned to "-".

sub workerLoadSubtitleIndex(path as Dynamic)
    path = spelunkrText(path)
    if path = "" or path = m.subPath then return
    index = spelunkrJson(m.base + path)
    if type(index) <> "roAssociativeArray" then return
    if type(index.tapes) <> "roAssociativeArray" then return
    tapes = {}
    tapes.SetModeCaseSensitive()
    for each key in index.tapes
        tape = index.tapes[key]
        tapes[key] = {file: spelunkrText(tape.file), source: spelunkrText(tape.source)}
    end for
    m.subIndex = tapes
    m.subPath = path
    print "Subtitle index: "; tapes.Count(); " tapes"
end sub

' Marks each program or commercial that has subtitles with {file, source}.
sub workerAnnotateSubs(events as Object)
    if m.subIndex.Count() = 0 then return
    prefix = "https://archive.org/download/"
    for each event in events
        if event.url <> invalid and event.kind <> "card"
            url = spelunkrText(event.url)
            if Left(url, Len(prefix)) = prefix
                rest = Mid(url, Len(prefix) + 1)
                slash = Instr(1, rest, "/")
                if slash > 1
                    identifier = Left(rest, slash - 1)
                    tape = m.subIndex[identifier]
                    if tape = invalid then tape = m.subIndex[identifier + "/" + subtitleStem(Mid(rest, slash + 1).DecodeUriComponent())]
                    if tape <> invalid then event.subs = tape
                end if
            end if
        end if
    end for
end sub

' "Folder/My File (1).ia.mp4" -> "My-File-1-ia", as Spelunkr names its keys.
function subtitleStem(path as String) as String
    name = path
    position = Instr(1, name, "/")
    while position > 0
        name = Mid(name, position + 1)
        position = Instr(1, name, "/")
    end while
    dot = 0
    position = Instr(1, name, ".")
    while position > 0
        dot = position
        position = Instr(position + 1, name, ".")
    end while
    if dot > 1 then name = Left(name, dot - 1)
    stem = m.subKeyRegex.ReplaceAll(name, "-")
    while Left(stem, 1) = "-"
        stem = Mid(stem, 2)
    end while
    while Len(stem) > 0 and Right(stem, 1) = "-"
        stem = Left(stem, Len(stem) - 1)
    end while
    return stem
end function

function workerUseCachedCues(entry as Object) as Boolean
    text = workerReadCache(workerCachePath("cues", entry.manifest))
    if text = "" then return false
    return workerPublishCues(entry, ParseJson(text))
end function

' Sends a tape's cues as {a: start ms, b: end ms, t: text} in time order.
function workerPublishCues(entry as Object, file as Dynamic) as Boolean
    if type(file) <> "roAssociativeArray" then return false
    if type(file.cues) <> "roArray" then return false
    language = spelunkrText(file.to)
    if language = "" then language = "en"
    cues = []
    for each cue in file.cues
        if type(cue) = "roAssociativeArray"
            text = spelunkrText(cue[language])
            if text = "" then text = spelunkrText(cue.text)
            if text <> "" then cues.Push({a: spelunkrWhole(cue.t0), b: spelunkrWhole(cue.t1), t: text})
        end if
    end for
    workerEmit({id: "", cuesFor: entry.manifest, cues: cues})
    return true
end function

' Website timing first. A failure in it must never cost the channel its listings,
' and an error in this thread would otherwise silently end all listing updates.
function workerBuildSchedule(manifest as Object, entry as Object, nowSec as Integer, windowStartSec as Integer, windowEndSec as Integer) as Dynamic
    result = invalid
    try
        if entry.epochSec <= nowSec then result = spelunkrBroadcast(manifest, workerPlatform(manifest.platform), entry, windowStartSec, windowEndSec)
    catch problem
        print "Broadcast timing failed for "; entry.id; ": "; problem.message
        result = invalid
    end try
    if result = invalid then result = spelunkrBuildSchedule(manifest.items, entry, nowSec, windowStartSec, windowEndSec)
    return result
end function

' The bumper list shared by every channel. It lives in one small file, fetched once.
function workerPlatform(path as Dynamic) as Dynamic
    if path = invalid then return invalid
    if m.platforms.DoesExist(path) then return m.platforms[path]
    platform = spelunkrJson(m.base + path)
    if type(platform) <> "roAssociativeArray" then return invalid
    platform = {bumps: platform.bumps}
    m.platforms[path] = platform
    return platform
end function

sub workerQueueDetails(entry as Object, events as Object)
    if entry.details = invalid or entry.details = "" then return
    indices = []
    for each event in events
        if event.kind = "video" then indices.Push(event.index)
    end for
    if indices.Count() = 0 then return
    request = {kind: "details", id: entry.id, manifest: entry.details, priority: entry.priority, indices: indices}
    if entry.priority then m.queue.Unshift(request) else m.queue.Push(request)
end sub

' Finds which archive.org server holds the files about to air, so the player can
' go to it directly instead of through a redirect on every request. Two small
' lookups per item: its server, then its folder on that server.
sub workerQueueResolves(entry as Object, events as Object)
    if m.resolved = invalid
        m.resolved = {}
        m.resolved.SetModeCaseSensitive()
    end if
    now = CreateObject("roDateTime").AsSeconds()
    queued = 0
    for each event in events
        if queued >= 3 then exit for
        if event.startSec + event.duration > now and event.url <> ""
            identifier = spelunkrArchiveIdentifier(event.url)
            if identifier <> "" and not m.resolved.DoesExist(identifier)
                ' Server and folder are independent lookups, so both go out together.
                m.resolved[identifier] = {server: "", dir: ""}
                base = "https://archive.org/metadata/" + identifier.EncodeUriComponent()
                serverRequest = {kind: "resolve", id: identifier, step: "server", priority: entry.priority, manifest: base + "/server"}
                dirRequest = {kind: "resolve", id: identifier, step: "dir", priority: entry.priority, manifest: base + "/dir"}
                if entry.priority
                    m.queue.Unshift(dirRequest)
                    m.queue.Unshift(serverRequest)
                else
                    m.queue.Push(serverRequest)
                    m.queue.Push(dirRequest)
                end if
                queued = queued + 1
            end if
        end if
    end for
end sub

sub workerResolveStep(entry as Object, answer as Dynamic)
    if type(answer) <> "roAssociativeArray" then return
    value = spelunkrText(answer.result)
    if value = "" then return
    parts = m.resolved[entry.id]
    if type(parts) <> "roAssociativeArray" then return
    if entry.step = "server"
        parts.server = value
    else if Left(value, 1) = "/"
        parts.dir = value
    end if
    if parts.server <> "" and parts.dir <> ""
        workerEmit({id: "", resolved: [{identifier: entry.id, base: "https://" + parts.server + parts.dir}]})
    end if
end sub

function spelunkrArchiveIdentifier(url as String) as String
    prefix = "https://archive.org/download/"
    if Left(url, Len(prefix)) <> prefix then return ""
    rest = Mid(url, Len(prefix) + 1)
    slash = Instr(1, rest, "/")
    if slash < 2 then return ""
    return Left(rest, slash - 1)
end function

sub workerPublishDescriptions(entry as Object, details as Dynamic)
    if type(details) <> "roAssociativeArray" then return
    if type(details.items) <> "roArray" then return
    descriptions = {}
    for each index in entry.indices
        if index < details.items.Count()
            detail = details.items[index]
            if type(detail) = "roAssociativeArray"
                text = spelunkrText(detail.description)
                if text <> "" then descriptions[index.ToStr()] = Left(text, 240)
            end if
        end if
    end for
    if descriptions.Count() > 0 then workerEmit({id: entry.id, ok: true, descriptions: descriptions})
end sub

sub workerExpireRequests()
    nowMs = m.elapsedTimer.TotalMilliseconds()
    for each key in m.inFlight.Keys()
        request = m.inFlight[key]
        if nowMs - request.startedMs > 10000
            request.transfer.AsyncCancel()
            m.inFlight.Delete(key)
            if request.entry.kind = "manifest" then workerEmit({id: request.entry.id, ok: false})
            if request.entry.kind = "day" then workerEmit({dayFor: request.entry.id, ok: false, events: []})
        end if
    end for
end sub

function spelunkrTransfer(url as String) as Object
    transfer = CreateObject("roUrlTransfer")
    ' Public HTTPS only needs the CA bundle. InitClientCertificates() is
    ' deprecated and was never needed here (no client-certificate servers).
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.EnableEncodings(true)
    transfer.AddHeader("Accept", "application/json")
    ' Spelunkr's data host answers only clients that name themselves.
    if m.userAgent = invalid
        m.userAgent = "spelunkr-roku/1.9"
        try
            m.userAgent = "spelunkr-roku/" + CreateObject("roAppInfo").GetVersion()
        catch problem
            m.userAgent = "spelunkr-roku/1.9"
        end try
    end if
    transfer.AddHeader("User-Agent", m.userAgent)
    transfer.SetUrl(url)
    return transfer
end function

function spelunkrJson(url as String) as Dynamic
    for attempt = 1 to 2
        if attempt > 1 then m.top.status = "Retrying live lineup..."
        transfer = spelunkrTransfer(url)
        port = CreateObject("roMessagePort")
        transfer.SetMessagePort(port)
        if transfer.AsyncGetToString()
            event = Wait(6000, port)
            if type(event) = "roUrlEvent"
                if event.GetInt() = 1 and event.GetResponseCode() >= 200 and event.GetResponseCode() < 300
                    response = event.GetString()
                    transfer = invalid
                    if response <> invalid
                        if response <> "" then return ParseJson(response)
                    end if
                end if
            else
                transfer.AsyncCancel()
            end if
        end if
        transfer = invalid
    end for
    return invalid
end function

function spelunkrCurrentVersion(versions as Dynamic, nowSec as Integer) as Dynamic
    if type(versions) <> "roArray" then return invalid
    if versions.Count() = 0 then return invalid
    selected = invalid
    earliest = invalid
    selectedTime = 0
    earliestTime = 0
    for each candidate in versions
        effective = candidate.effectiveAtMs
        if effective = invalid then effective = candidate.epochMs
        if effective = invalid then continue for
        effectiveSec = spelunkrMsToSeconds(effective)
        if earliest = invalid or effectiveSec < earliestTime
            earliest = candidate
            earliestTime = effectiveSec
        end if
        if effectiveSec <= nowSec and (selected = invalid or effectiveSec >= selectedTime)
            selected = candidate
            selectedTime = effectiveSec
        end if
    end for
    if selected = invalid then selected = earliest
    if selected = invalid then return invalid
    ' epochMs is the start of this version's broadcast clock. It can be earlier
    ' than effectiveAtMs, which only says when the version takes over.
    epoch = selected.epochMs
    if epoch = invalid then epoch = selected.effectiveAtMs
    startIndex = 0
    if selected.startIndex <> invalid then startIndex = Int(Val(spelunkrText(selected.startIndex)))
    epochSec = spelunkrMsToSeconds(epoch)
    remainder = bcToInteger(epoch * 1# - epochSec * 1000#)
    return {manifest: selected.manifest, details: spelunkrText(selected.details), version: selected.v, epochSec: epochSec, epochMsRem: remainder, startIndex: startIndex}
end function

' Upstream times are 13-digit milliseconds, too large for a 32-bit Integer. All
' app time is whole epoch seconds, so nothing can overflow in `seconds * 1000`.
function spelunkrMsToSeconds(value as Dynamic) as Integer
    return bcSeconds(value * 1#)
end function

' Lays the broadcast out on the wall clock: the first cycle runs from startIndex
' to the end of the list, later cycles from the top. Every event carries its
' absolute start, so "what is on now" never depends on when the app loaded it.
function spelunkrBuildSchedule(items as Object, entry as Object, nowSec as Integer, windowStartSec as Integer, windowEndSec as Integer) as Dynamic
    count = items.Count()
    if count = 0 then return invalid
    startIndex = entry.startIndex
    if startIndex < 0 or startIndex >= count then startIndex = 0
    durations = []
    totalSeconds = 0
    firstCycleSeconds = 0
    for index = 0 to count - 1
        itemDuration = Int(Val(spelunkrText(items[index].duration)))
        if itemDuration < 0 then itemDuration = 0
        durations.Push(itemDuration)
        totalSeconds = totalSeconds + itemDuration
        if index >= startIndex then firstCycleSeconds = firstCycleSeconds + itemDuration
    end for
    if totalSeconds <= 0 then return invalid

    epochSec = entry.epochSec
    ' A version not on air yet (or a wrong device clock) still has to show something.
    if epochSec > nowSec then epochSec = windowStartSec
    cursor = startIndex
    eventStartSec = epochSec
    if windowStartSec > epochSec
        elapsed = windowStartSec - epochSec
        if elapsed >= firstCycleSeconds
            elapsed = (elapsed - firstCycleSeconds) mod totalSeconds
            cursor = 0
        end if
        eventStartSec = windowStartSec - elapsed
        guard = 0
        while guard <= count and elapsed >= durations[cursor]
            elapsed = elapsed - durations[cursor]
            eventStartSec = eventStartSec + durations[cursor]
            cursor = (cursor + 1) mod count
            guard = guard + 1
        end while
    end if

    events = []
    guard = 0
    while eventStartSec < windowEndSec and guard < 400
        itemDuration = durations[cursor]
        if itemDuration > 0
            event = spelunkrItem(items[cursor], cursor)
            event.duration = itemDuration
            event.startSec = eventStartSec
            events.Push(event)
            eventStartSec = eventStartSec + itemDuration
        end if
        cursor = (cursor + 1) mod count
        guard = guard + 1
    end while
    return {id: entry.id, ok: true, events: events, endSec: eventStartSec}
end function

function spelunkrItem(item as Object, index as Integer) as Object
    ' Manifests mostly use `id` + `mp4`, but some archive records use `file`
    ' and a few publish a ready-to-play URL. Resolve all of those here so the
    ' guide and player cannot disagree about whether a program is playable.
    identifier = spelunkrFirstText(item, ["id", "identifier", "archiveId", "archive"])
    fileName = spelunkrFirstText(item, ["mp4", "file", "filename", "videoFile", "sourceFile"])
    url = spelunkrFirstText(item, ["url", "videoUrl", "streamUrl", "src", "playlist"])
    streamFormat = spelunkrFirstText(item, ["streamFormat", "mimeType"])
    if url = "" and fileName <> "" and (Instr(1, LCase(fileName), "https://") = 1 or Instr(1, LCase(fileName), "http://") = 1)
        url = fileName
    end if
    if url = "" and identifier <> "" and fileName <> ""
        url = "https://archive.org/download/" + identifier + "/" + spelunkrPathEscape(fileName)
    end if
    if streamFormat = ""
        if LCase(Right(url, 5)) = ".m3u8" or Instr(1, LCase(url), ".m3u8?") > 0
            streamFormat = "hls"
        else
            streamFormat = "mp4"
        end if
    end if
    title = spelunkrText(item.title)
    if title = "" then title = identifier
    ' `inS` is where the broadcast starts inside the file, for recordings with a
    ' trimmed head. `duration` already excludes the trim.
    fileStart = 0
    if item.inS <> invalid then fileStart = Int(Val(spelunkrText(item.inS)))
    if fileStart < 0 then fileStart = 0
    return {kind: "video", index: index, title: title, description: Left(spelunkrText(item.description), 240), series: spelunkrFirstText(item, ["series", "seriesTitle", "show", "showTitle"]), year: spelunkrText(item.year), url: url, streamFormat: streamFormat, inS: fileStart, moov: spelunkrWhole(item.moov)}
end function

function spelunkrWhole(value as Dynamic) as Integer
    if value = invalid then return 0
    number = Int(Val(spelunkrText(value)))
    if number < 0 then return 0
    return number
end function

function spelunkrFirstText(item as Object, fields as Object) as String
    if type(item) <> "roAssociativeArray" then return ""
    for each fieldName in fields
        if item.DoesExist(fieldName)
            value = spelunkrText(item[fieldName])
            if value <> "" then return value
        end if
    end for
    return ""
end function

function spelunkrText(value as Dynamic) as String
    if value = invalid then return ""
    if type(value) = "String" then return value
    return value.ToStr()
end function

function spelunkrPathEscape(value as String) as String
    ' Archive filenames include unicode punctuation, ampersands, slashes and
    ' other reserved characters. Encode the complete filename as one URL path
    ' component (UTF-8), rather than leaving Roku with a malformed URL.
    return value.EncodeUriComponent()
end function

' ---- Weather for the guide header (Options > Weather) ----------------------------
' The ZIP code becomes a place with Zippopotam.us, then Open-Meteo gives the
' current temperature and conditions. Both are free and need no key; only the
' ZIP code and that place's coordinates are sent.
sub workerWeather(request as Object)
    if m.weatherPlaces = invalid then m.weatherPlaces = {}
    country = LCase(request.country)
    if country = "" then country = "us"
    zip = workerPostcode(country, request.zip)
    key = country + "/" + zip
    place = m.weatherPlaces[key]
    ' Zippopotam.us first where it covers the country (exact postcodes), then
    ' Open-Meteo's place search, which takes postcodes or town names nearly anywhere.
    if place = invalid and workerZippoCountry(country)
        found = spelunkrJson("https://api.zippopotam.us/" + key)
        if type(found) = "roAssociativeArray" and type(found.places) = "roArray"
            if found.places.Count() > 0
                first = found.places[0]
                place = {lat: first["latitude"], lon: first["longitude"], name: first["place name"]}
            end if
        end if
    end if
    if place = invalid
        name = request.zip.Trim().Replace(" ", "%20")
        found = spelunkrJson("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&format=json&countryCode=" + UCase(country) + "&name=" + name)
        if type(found) = "roAssociativeArray" and type(found.results) = "roArray"
            if found.results.Count() > 0
                first = found.results[0]
                place = {lat: first.latitude.ToStr(), lon: first.longitude.ToStr(), name: textOfWeather(first.name)}
            end if
        end if
    end if
    if place <> invalid then m.weatherPlaces[key] = place
    if place = invalid
        workerEmit({weather: {ok: false, reason: "zip"}})
        return
    end if
    unit = "fahrenheit"
    if request.unit = "C" then unit = "celsius"
    url = "https://api.open-meteo.com/v1/forecast?latitude=" + place.lat + "&longitude=" + place.lon + "&current=temperature_2m,weather_code,is_day&temperature_unit=" + unit
    data = spelunkrJson(url)
    if type(data) <> "roAssociativeArray" or type(data.current) <> "roAssociativeArray"
        workerEmit({weather: {ok: false, reason: "network"}})
        return
    end if
    now = data.current
    workerEmit({weather: {ok: true, temp: now.temperature_2m, code: now.weather_code, day: now.is_day, place: place.name}})
end sub

' A postcode in the form Zippopotam.us looks up: Canada and the UK by their first
' part (M5V, SW1A), the Netherlands by its four digits, others as typed.
function workerPostcode(country as String, code as String) as String
    code = UCase(code.Trim())
    if country = "ca"
        return Left(code.Replace(" ", ""), 3)
    else if country = "gb"
        space = Instr(1, code, " ")
        if space > 0 then return Left(code, space - 1)
        if Len(code) > 4 then return Left(code, Len(code) - 3)
        return code
    else if country = "nl"
        return Left(code.Replace(" ", ""), 4)
    end if
    return code.Replace(" ", "%20")
end function

' Countries Zippopotam.us has postcodes for.
function workerZippoCountry(country as String) as Boolean
    list = "ad ar as at au bd be bg br ca ch cz de dk do es fi fo fr gb gf gg gl gp gt gu gy hr hu im in is it je jp li lk lt lu mc md mh mk mp mq mx my nl no nz ph pk pl pm pr pt re ru se si sj sk sm th tr us va vi yt za"
    return Instr(1, " " + list + " ", " " + country + " ") > 0
end function

function textOfWeather(value as Dynamic) as String
    if value = invalid then return ""
    return value
end function
