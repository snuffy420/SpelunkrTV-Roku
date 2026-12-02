sub init()
    m.top.functionName = "buildAndCacheLogos"
end sub

' Prefer a bundled channel PNG when present. Channels without a bundled icon
' fall back to Spelunkr's official pixel rows, rendered off-thread and cached in
' cachefs so later launches only check local files.
sub buildAndCacheLogos()
    results = []
    publishedCount = 0
    fs = CreateObject("roFileSystem")
    channels = m.top.channels
    for index = 0 to channels.Count() - 1
        result = logoTaskRenderOne(channels[index], fs)
        if result <> invalid then results.Push(result)
        ' Publish small batches while fallback PNGs are being generated. The
        ' scene can fill logos as they resolve, even if the user changes pages.
        if (index + 1) mod 4 = 0 and results.Count() > publishedCount
            logoTaskPublishResults(results)
            publishedCount = results.Count()
        end if
    end for
    if results.Count() > publishedCount then logoTaskPublishResults(results)
    m.top.status = "Resolved " + results.Count().ToStr() + " channel logos"
    m.top.complete = true
end sub

sub logoTaskPublishResults(results as Object)
    published = []
    for each result in results
        published.Push(result)
    end for
    m.top.logos = published
end sub

function logoTaskRenderOne(channel as Object, fs as Object) as Dynamic
    try
        safeId = CreateObject("roRegex", "[^A-Za-z0-9_-]", "").Replace(channel.id, "_")
        if safeId = "" then return invalid
        bundledPath = "pkg:/images/logos/" + safeId + ".png"
        bundledStat = fs.Stat(bundledPath)
        if type(bundledStat) = "roAssociativeArray"
            if bundledStat.type = "file" and bundledStat.size > 8
                return {id: channel.id, uri: bundledPath}
            end if
        end if

        logo = channel.logoData
        if type(logo) <> "roAssociativeArray" then return invalid
        if type(logo.rows) <> "roArray" then return invalid
        if logo.rows.Count() = 0 then return invalid
        if type(logo.rows[0]) <> "String" and type(logo.rows[0]) <> "roString" then return invalid
        rows = logo.rows
        width = Len(rows[0])
        height = rows.Count()
        if width < 1 or height < 1 or width > 64 or height > 64 then return invalid

        ' Versioned namespace prevents a previously mis-colored cached PNG from
        ' surviving this renderer fix on the user's Roku.
        imagePath = "cachefs:/spelunkr_logo_v6_" + safeId + ".png"
        signaturePath = "cachefs:/spelunkr_logo_v6_" + safeId + ".sig"
        signature = logoSignature(logo)
        cached = false
        stat = fs.Stat(imagePath)
        if type(stat) = "roAssociativeArray"
            if stat.type = "file" and stat.size > 8
                if ReadAsciiFile(signaturePath) = signature then cached = true
            end if
        end if

        if not cached
            palette = spelunkrLogoPalette(logo)
            bitmap = CreateObject("roBitmap", {width: width * 3, height: height * 3, AlphaEnable: true})
            if bitmap = invalid then return invalid
            ' Draw same-color horizontal runs, preserving the site's pixel edges.
            for y = 0 to height - 1
                row = rows[y]
                runStart = -1
                runKey = ""
                runColor = 0
                for x = 0 to width
                    key = ""
                    color = 0
                    if x < width
                        key = Mid(row, x + 1, 1)
                        if palette.DoesExist(key) then color = palette[key]
                    end if
                    if color <> 0 and runStart >= 0 and key = runKey
                        ' Continue the current run.
                    else
                        if runStart >= 0 then bitmap.DrawRect(runStart * 3, y * 3, (x - runStart) * 3, 3, runColor)
                        if color <> 0
                            runStart = x
                            runKey = key
                            runColor = color
                        else
                            runStart = -1
                            runKey = ""
                        end if
                    end if
                end for
            end for
            bitmap.Finish()
            png = bitmap.GetPng(0, 0, width * 3, height * 3)
            if png = invalid then return invalid
            if not png.WriteFile(imagePath) then return invalid
            if not WriteAsciiFile(signaturePath, signature) then return invalid
            stat = fs.Stat(imagePath)
            if type(stat) <> "roAssociativeArray" then return invalid
            if stat.type <> "file" or stat.size <= 8 then return invalid
        end if
        return {id: channel.id, uri: imagePath}
    catch problem
        print "Logo generation skipped for "; channel.id; ": "; problem.message
    end try
    return invalid
end function

function logoSignature(logo as Object) as String
    ' Include every source pixel and the primary color used by the website.
    value = logo.color + "|"
    for each row in logo.rows
        value = value + row + ";"
    end for
    return value
end function

function spelunkrLogoPalette(logo as Object) as Object
    ' Port of spelunkr.tv's cM()/zu() SVG logo renderer and F2 token colors.
    palette = {"k": &h0B0F26FF, "n": &h2A3580FF, "s": &h8899CCFF, "p": &hE8EAF0FF, "g": &hFFD740FF, "o": &hD2500CFF, "r": &hC8143CFF}
    colorText = logo.color
    if Len(colorText) <> 7 or Left(colorText, 1) <> "#" then colorText = "#666666"
    red = spelunkrHexByte(Mid(colorText, 2, 2)) / 255.0
    green = spelunkrHexByte(Mid(colorText, 4, 2)) / 255.0
    blue = spelunkrHexByte(Mid(colorText, 6, 2)) / 255.0
    high = red
    if green > high then high = green
    if blue > high then high = blue
    low = red
    if green < low then low = green
    if blue < low then low = blue
    delta = high - low
    hue = 0.0
    saturation = 0.0
    if delta > 0.0
        if high > 0.0 then saturation = delta / high
        if high = red
            hue = (green - blue) / delta
            if green < blue then hue = hue + 6.0
        else if high = green
            hue = ((blue - red) / delta) + 2.0
        else
            hue = ((red - green) / delta) + 4.0
        end if
        hue = hue / 6.0
    end if
    value = high
    hueDegrees = hue * 360.0
    palette["c"] = spelunkrHexColor(colorText)
    palette["d"] = spelunkrHsvColor(spelunkrHueToward(hueDegrees, 255.0, 14.0), spelunkrMinimum(100.0, saturation * 110.0), value * 60.0)
    ' HSV helper accepts percentages; convert V to 0..100 before lifting it.
    palette["l"] = spelunkrHsvColor(spelunkrHueToward(hueDegrees, 50.0, 10.0), saturation * 60.0, value * 100.0 + (100.0 - value * 100.0) * 0.6)
    return palette
end function

function spelunkrHexByte(pair as String) as Integer
    digits = "0123456789ABCDEF"
    value = 0
    for index = 1 to 2
        digit = InStr(1, digits, UCase(Mid(pair, index, 1))) - 1
        if digit < 0 then return 255
        value = value * 16 + digit
    end for
    return value
end function

' Match the website's SVG token derivation (HSV), hue shifts and rounding.
function spelunkrHueToward(hue as Float, target as Float, maxStep as Float) as Float
    delta = (target - hue + 540.0) - 360.0 * Int((target - hue + 540.0) / 360.0) - 180.0
    direction = 0.0
    if delta > 0.0 then direction = 1.0 else if delta < 0.0 then direction = -1.0
    shifted = hue + direction * spelunkrMinimum(maxStep, Abs(delta))
    return shifted - 360.0 * Int(shifted / 360.0)
end function

function spelunkrHsvColor(hue as Float, saturation as Float, value as Float) as Integer
    sat = saturation / 100.0
    val = value / 100.0
    red = spelunkrHsvByte(hue, sat, val, 5.0)
    green = spelunkrHsvByte(hue, sat, val, 3.0)
    blue = spelunkrHsvByte(hue, sat, val, 1.0)
    return red * 16777216 + green * 65536 + blue * 256 + 255
end function

function spelunkrHsvByte(hue as Float, saturation as Float, value as Float, offset as Float) as Integer
    angle = (offset + hue / 60.0) - 6.0 * Int((offset + hue / 60.0) / 6.0)
    triangle = spelunkrMinimum(spelunkrMinimum(angle, 4.0 - angle), 1.0)
    if triangle < 0.0 then triangle = 0.0
    channel = value - value * saturation * triangle
    return Int(channel * 255.0 + 0.5)
end function

function spelunkrMinimum(a as Float, b as Float) as Float
    if a < b then return a
    return b
end function

function spelunkrHexColor(colorText as String) as Integer
    red = spelunkrHexByte(Mid(colorText, 2, 2))
    green = spelunkrHexByte(Mid(colorText, 4, 2))
    blue = spelunkrHexByte(Mid(colorText, 6, 2))
    return red * 16777216 + green * 65536 + blue * 256 + 255
end function
