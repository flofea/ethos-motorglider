--[[
  XMotorGlider widgets für FrSky Ethos (X20 / X20RS, 800x480)
  - "XMotorGlider Flug"     : Flugscreen (Vario-Farbfeld, Höhe mit Barogramm, Antrieb)
  - "XMotorGlider Historie" : alle gespeicherten Flüge

  Beide teilen sich eine CSV-Datei pro Modell: LOGS:/xmotorglider/<Modellname>.csv
  (nicht im Skriptordner, denn dort löscht ein Deploy alle fremden Dateien)
  Ziffern und Phasen-Symbole liegen als Masken in den Ordnern ziffern/ und phasen/,
  die Schrift der Warnmelder in schrift/
  Geeignet für "Vollbild" (784x316) und "Vollbild randlos" (800x480).
]]

local DIR         = "SCRIPTS:/xmotorglider/"   -- wie "tgt_name" in .vscode/deploy.json
local LOG_DIR     = "LOGS:/xmotorglider"
local START_SPEED = 20     -- km/h: darüber gilt das Modell als fliegend
local START_ALT   = 15     -- m:    alternativ Höhe über dem Boden
local START_TIME  = 2      -- s:    so lange muss die Start-Bedingung anliegen
local LAND_SPEED  = 5      -- km/h: darunter + kaum Vario = gelandet
local LAND_TIME   = 15     -- s:    so lange muss die Lande-Bedingung anliegen
local QUIET_RANGE = 1.5    -- m:    ohne GPS: so wenig darf sich die Höhe nach der Landung ändern
local QUIET_LOW   = 20     -- s:    ... so lange nahe der Starthöhe
local QUIET_HIGH  = 60     -- s:    ... so lange deutlich über der Starthöhe (Hang)
local VARIO_ALPHA = 0.15   -- Glättung für "bestes Steigen"
local HIST_CHUNK  = 12     -- Zeilen pro Durchlauf (Ethos begrenzt die Rechenzeit)
local HIST_CHECK  = 2      -- s:    so oft prüft die Historie die Datei
local BARO_N      = 90     -- Punkte im Barogramm ...
local BARO_DT     = 2      -- ... alle 2 s = 3 Minuten
local GYRO_TIME   = 10     -- s:    so lange nach dem Start warnt "Gyro an" noch
local GREY_TIME   = 10     -- s:    so lange entfärbt eine neue rote Warnung im Flug
local GREY_SOFT   = 0.6    -- Gelb am Boden entfärbt nur teilweise
local HOLD_TIME   = 3      -- s:    so lange muss eine Spannung unter dem Grenzwert liegen
local LOST_SHOW   = 60     -- s:    "Telemetrie weg" bleibt höchstens so lange stehen
local PAINT_DT    = 0.1    -- s:    höchstens 10 Bilder pro Sekunde

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------
local function now() return os.clock() end

-- Wert einer Quelle; nil, wenn nicht gewählt oder Telemetrie verloren.
-- Ethos behält nach einem Verbindungsabbruch den letzten Wert, nur state() wird false.
-- Knüppel, Schalter und Kanäle melden state() anders, daher nur bei Telemetrie prüfen.
local function readSource(src)
  if src:category() == CATEGORY_TELEMETRY_SENSOR and not src:state() then return nil end
  return src:value()
end
local function sval(src)
  if src == nil then return nil end
  local ok, v = pcall(readSource, src)
  -- NaN und unendlich aussortieren: string.format bricht damit ab
  if ok and type(v) == "number" and v > -1e9 and v < 1e9 then return v end
  return nil
end

local function comma(s) return (string.gsub(s, "%.", "@i18n(format.decimal)@")) end

local function fmtVario(v)
  if v == nil then return "--" end
  local r = math.floor(math.abs(v) * 10 + 0.5) / 10
  return comma(string.format("%s%.1f", (v < 0 and r > 0) and "-" or "+", r))
end

local function fmtInt(v)
  if v == nil then return "--" end
  return string.format("%d", math.floor(v + 0.5))
end

local fmtMMSS
function fmtMMSS(sec)
  if sec == nil then return "--" end
  sec = math.floor(sec + 0.5)
  if sec < 0 then return "-" .. fmtMMSS(-sec) end      -- abgelaufener Countdown
  local h, m, s = sec // 3600, (sec % 3600) // 60, sec % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
  return string.format("%d:%02d", m, s)
end

local function fmtHMM(sec)
  sec = math.floor((sec or 0) / 60 + 0.5)
  return string.format("%d:%02d", sec // 60, sec % 60)
end

local function dateStr(fmt)
  local ok, s = pcall(os.date, fmt)
  if ok and s then return s end
  return "--"
end

-- Im Logbuch steht das Datum als JJJJ-MM-TT, unabhängig von der Sprache.
-- Einträge älterer Versionen haben kein Jahr und bleiben, wie sie sind.
local function splitDate(datum)
  return string.match(datum or "", "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
end

local function ensureDir(path)
  if not os.stat(path) then os.mkdir(path) end
end

local logReady = {}
local function modelFile()
  local name = "modell"
  local ok, n = pcall(function() return model.name() end)
  if ok and n and n ~= "" then name = n end
  name = string.gsub(name, "[^%w%-_]", "_") .. ".csv"
  local path = LOG_DIR .. "/" .. name
  if not logReady[path] then
    logReady[path] = true
    ensureDir("LOGS:")                  -- os.mkdir legt nur eine Ebene an
    ensureDir(LOG_DIR)
  end
  return path
end

---------------------------------------------------------------------------
-- Logbuch (CSV)
---------------------------------------------------------------------------
local CSV_HEADER = "nr;datum;zeit;dauer_s;max_hoehe;max_speed;steigen;motor_s;starts;akku_start;akku_ende"

local function fileSize(path)
  local f = io.open(path, "r")
  if not f then return -1 end
  local n = f:seek("end")
  f:close()
  return n or 0
end

-- Eine CSV-Zeile in einen Flug umwandeln (nil bei Kopf- oder Leerzeile)
local function parseFlight(line)
  line = string.gsub(line, "\r", "")
  if line == "" or string.sub(line, 1, 2) == "nr" then return nil end
  local c = {}
  for field in string.gmatch(line .. ";", "([^;]*);") do c[#c + 1] = field end
  if #c < 11 then return nil end
  return {
    nr = tonumber(c[1]), datum = c[2], zeit = c[3],
    dauer = tonumber(c[4]), maxh = tonumber(c[5]), maxv = tonumber(c[6]),
    steig = tonumber(c[7]), motor = tonumber(c[8]), starts = tonumber(c[9]),
    akku0 = tonumber(c[10]), akku1 = tonumber(c[11]),
  }
end

-- Nummer des letzten Flugs: nur das Dateiende lesen, nicht das ganze Logbuch
local function lastFlight(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local size = f:seek("end") or 0
  f:seek("set", math.max(0, size - 200))
  local last
  if size > 200 then f:read("l") end    -- angeschnittene Zeile verwerfen
  while true do
    local line = f:read("l")
    if line == nil then break end
    local r = parseFlight(line)
    if r and r.nr then last = r end
  end
  f:close()
  return last
end

local function flightLine(r)
  return string.format("%d;%s;%s;%s;%s;%s;%.1f;%s;%d;%s;%s",
    r.nr, r.datum, r.zeit, fmtInt(r.dauer), fmtInt(r.maxh or 0), fmtInt(r.maxv or 0),
    math.max(0, r.steig or 0), fmtInt(r.motor or 0), r.starts or 0,
    r.akku0 and fmtInt(r.akku0) or "", r.akku1 and fmtInt(r.akku1) or "")
end

local function appendFlight(path, r, recovered)
  local last = lastFlight(path)
  -- Schon gespeichert? (Ausschalten genau zwischen Eintragen und Aufräumen)
  if recovered and last and last.datum == r.datum and last.zeit == r.zeit then return true end
  r.nr = (last and last.nr or 0) + 1
  local newFile = fileSize(path) <= 0
  local f = io.open(path, "a")
  if not f then return false end
  if newFile then f:write(CSV_HEADER .. "\n") end
  f:write(flightLine(r) .. "\n")
  f:close()
  return true
end

-- Zwischenstand des laufenden Flugs, damit er beim Ausschalten nicht verloren geht.
-- pending[Logbuch] = { t = zuletzt geschrieben, t0 = Flugbeginn }, false = nichts offen
local PEND_DT, PEND_ORPHAN = 10, 25     -- s
local pending = {}

local function pendingPath(file) return file .. ".tmp" end

local function writePending(file, r, t, t0)
  local f = io.open(pendingPath(file), "w")
  if not f then return end
  r.nr = 0
  f:write(flightLine(r) .. ";ok\n")      -- "ok" am Ende: Zeile ist vollständig
  f:close()
  pending[file] = { t = t, t0 = t0 }
end

local function clearPending(file)
  if pending[file] == false then return end
  pcall(os.remove, pendingPath(file))
  pending[file] = false
end

-- Offenen Zwischenstand als Flug eintragen
local function recoverPending(file)
  local f = io.open(pendingPath(file), "r")
  if f then
    local line = f:read("l") or ""
    f:close()
    local r = string.sub(line, -3) == ";ok" and parseFlight(line)
    if r and not appendFlight(file, r, true) then return end
  end
  pending[file] = nil
  if f then clearPending(file) else pending[file] = false end
end

-- Nach dem Einschalten, oder wenn das Widget mitten im Flug neu angelegt wurde
local function checkPending(file, t)
  local p = pending[file]
  if p == nil or (p and (t - p.t > PEND_ORPHAN or t < p.t)) then recoverPending(file) end
end

---------------------------------------------------------------------------
-- Farben
---------------------------------------------------------------------------
local PAL = {
  dark  = { bg={7,27,34},     panel={14,42,51},    fg={239,250,247}, mute={143,176,179},
            line={36,70,80},  up={182,242,60},     down={255,112,89}, motor={255,193,59},
            bad={255,112,89}, warn={255,193,59},   best={182,242,60}, bar={76,127,134},
            phase={92,211,242}, tile={12,50,60}, idle={27,72,83},
            speed={190,150,255}, land={190,200,203}, power={255,112,89} },
  light = { bg={255,255,255}, panel={230,239,239}, fg={7,27,34},      mute={68,97,106},
            line={195,211,212}, up={124,203,28},   down={255,106,80}, motor={229,154,0},
            bad={191,44,23},  warn={143,86,0},     best={62,122,0},   bar={140,170,175},
            phase={60,180,214}, tile={213,228,229}, idle={176,199,202},
            speed={168,126,245}, land={150,162,166}, power={255,106,80} },
}
local INK = {7,27,34}      -- Schrift auf farbigen Flächen, in beiden Varianten dunkel

local cache = {}
-- Farbe entfärben: t = 0 unverändert ... 1 grau. Kräftige Farben werden dabei dunkler,
-- damit keine helle graue Fläche mit der Warnung konkurriert.
local function greyed(v, t)
  if t == 0 then return v end
  local hi, lo = math.max(v[1], v[2], v[3]), math.min(v[1], v[2], v[3])
  local g = (0.299 * v[1] + 0.587 * v[2] + 0.114 * v[3]) * (1 - 0.42 * (hi - lo) / 255)
  return { v[1] + (g - v[1]) * t, v[2] + (g - v[2]) * t, v[3] + (g - v[3]) * t }
end

-- grey: 0 = volle Farbe, 1 = teilweise, 2 = ganz entfärbt. c.full ist immer die volle Palette.
local colors
function colors(theme, grey)
  local dark = true
  if theme == 2 then dark = false
  elseif theme ~= 1 then
    local ok, d = pcall(lcd.darkMode)
    if ok and d ~= nil then dark = d end
  end
  local name = dark and "dark" or "light"
  local set = cache[name]
  if set == nil then set = {}; cache[name] = set end
  grey = grey or 0
  if set[grey] then return set[grey] end
  local p, c = {}, {}
  for k, v in pairs(PAL[name]) do p[k] = greyed(v, grey == 2 and 1 or grey * GREY_SOFT) end
  for k, v in pairs(p) do c[k] = lcd.RGB(math.floor(v[1]), math.floor(v[2]), math.floor(v[3])) end
  c.ink = lcd.RGB(INK[1], INK[2], INK[3])
  local function mix(a, b, t)
    return lcd.RGB(math.floor(a[1] + (b[1] - a[1]) * t), math.floor(a[2] + (b[2] - a[2]) * t),
                   math.floor(a[3] + (b[3] - a[3]) * t))
  end
  -- gedämpfte Flächen für Barogramm und Vario-Band
  for _, k in ipairs({ "up", "down", "motor" }) do
    c[k .. "Fill"] = mix(p.bg, p[k], 0.24)
    c[k .. "Band"] = mix(p[k], INK, 0.16)
  end
  c.flat, c.flatFill = c.mute, mix(p.bg, p.mute, 0.24)
  c.neutralBand = mix(p.panel, p.fg, 0.14)
  -- Warnmelder: reine Signalfarben, Rot mit weißer, Gelb mit schwarzer Schrift.
  -- "in Ordnung" bleibt unauffällig grau
  c.black, c.white = lcd.RGB(0, 0, 0), lcd.RGB(255, 255, 255)
  c.badSig, c.warnSig = lcd.RGB(225, 0, 20), lcd.RGB(255, 208, 0)
  c.okSig  = dark and lcd.RGB(26, 29, 32) or lcd.RGB(222, 225, 228)
  c.okText = dark and lcd.RGB(122, 128, 136) or lcd.RGB(104, 110, 118)
  -- Werte mit Warnung, lesbar auf dem jeweiligen Hintergrund
  c.badVal  = dark and lcd.RGB(255, 58, 48) or lcd.RGB(210, 0, 16)
  c.warnVal = dark and c.warnSig or lcd.RGB(184, 92, 0)
  c.full = grey == 0 and c or colors(theme, 0)
  set[grey] = c
  return c
end

---------------------------------------------------------------------------
-- Zeichnen: Entwurfskoordinaten 800 x 480, Texte sitzen auf der Grundlinie
---------------------------------------------------------------------------
local D = { sx = 1, sy = 1 }
local SIZES = {
  big     = { vario = 156, alt = 128, altBig = 156, altLong = 104, time = 84, timeLong = 64, val = 50, sum = 42, max = 34 },
  compact = { vario = 104, alt = 84,  altBig = 104, altLong = 78, time = 50, timeLong = 42, val = 34, sum = 28, max = 28 },
}

local function setup()
  local W, H = lcd.getWindowSize()
  D.W, D.H, D.sx, D.sy = W, H, W / 800, H / 480
  D.compact = H < 400
  D.n = D.compact and SIZES.compact or SIZES.big
  D.label = D.compact and FONT_XS_BOLD or FONT_S_BOLD
  D.unit  = D.compact and FONT_XS or FONT_S
  D.row   = D.compact and FONT_S or FONT_STD
end
local function X(x) return math.floor(x * D.sx + 0.5) end
local function Y(y) return math.floor(y * D.sy + 0.5) end

local function rect(x, y, w, h, col)
  lcd.color(col)
  local x0, y0 = X(x), Y(y)
  lcd.drawFilledRectangle(x0, y0, math.max(1, X(x + w) - x0), math.max(1, Y(y + h) - y0))
end

local function text(x, y, s, font, col, align)
  lcd.font(font)
  lcd.color(col)
  local _, h = lcd.getTextSize(s)
  lcd.drawText(X(x), Y(y) - math.floor(h * 0.78 + 0.5), s, align or LEFT)
end

-- Ziffern-Masken, werden bei Bedarf geladen
local GLYPH = { ["+"] = "p", ["-"] = "m", [","] = "k", [":"] = "d", ["."] = "q" }
local masks = {}
local function mask(size, ch)
  local set = masks[size]
  if set == nil then set = {}; masks[size] = set end
  local m = set[ch]
  if m == nil then
    local ok, r = pcall(lcd.loadMask, DIR .. "ziffern/" .. size .. (GLYPH[ch] or ch) .. ".png")
    m = ok and r or false
    if m then
      local okW, w = pcall(function() return m:width() end)
      m = okW and w and w > 0 and { m = r, w = w } or false
    end
    set[ch] = m
  end
  return m
end

-- Zahl zeichnen; x = linke Kante oder (right) rechte Kante. Liefert die Pixelbreite.
local function number(x, y, s, size, col, right)
  local w, n, gl = 0, #s, {}
  for i = 1, n do
    local g = mask(size, string.sub(s, i, i))
    if not g then                       -- Ordner "ziffern" fehlt: Systemschrift
      text(x, y, s, size > 60 and FONT_XXL or FONT_XL, col, right and RIGHT or LEFT)
      return (lcd.getTextSize(s))
    end
    gl[i] = g
    w = w + g.w
  end
  lcd.color(col)
  local px, py = X(x) - (right and w or 0), Y(y) - math.floor(size * 0.72 + 0.5)
  for i = 1, n do
    lcd.drawMask(px, py, gl[i].m)
    px = px + gl[i].w
  end
  return w
end

-- Großbuchstaben, Ziffern und Zeichen der Warnmelder (schrift/<Größe>_<Bytes>.png)
local letters = {}
local function letter(size, ch)
  local set = letters[size]
  if set == nil then set = {}; letters[size] = set end
  local m = set[ch]
  if m == nil then
    local id = ""
    for i = 1, #ch do id = id .. string.byte(ch, i) end
    local ok, mk = pcall(lcd.loadMask, DIR .. "schrift/" .. size .. "_" .. id .. ".png")
    m = false
    if ok and mk then
      local okW, w = pcall(function() return mk:width() end)
      if okW and w and w > 0 then m = { m = mk, w = w } end
    end
    set[ch] = m
  end
  return m
end

local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"
-- Text mittig in der größten Schrift, die in maxW Pixel passt; yMid = Mitte der Großbuchstaben (Pixel)
local function caps(xMid, yMid, s, sizes, maxW, col)
  local size, w
  for i = 1, #sizes do
    size, w = sizes[i], 0
    for ch in string.gmatch(s, UTF8) do
      if ch == " " then w = w + size * 0.22
      else
        local g = letter(size, ch)
        if not g then                   -- Ordner "schrift" fehlt: Systemschrift
          lcd.font(#sizes > 1 and D.row or D.unit)
          lcd.color(col)
          local _, h = lcd.getTextSize(s)
          lcd.drawText(xMid, math.floor(yMid - h / 2), s, CENTERED)
          return
        end
        w = w + g.w
      end
    end
    if w <= maxW then break end
  end
  lcd.color(col)
  local px, py = xMid - w / 2, math.floor(yMid + size * 0.35 + 0.5) - math.floor(size * 0.92 + 0.5)
  for ch in string.gmatch(s, UTF8) do
    if ch == " " then px = px + size * 0.22
    else
      local g = letter(size, ch)
      lcd.drawMask(math.floor(px + 0.5), py, g.m)
      px = px + g.w
    end
  end
end

local function valueUnit(x, y, val, unit, size, col, c)
  local w = number(x, y, val, size, col)
  if unit ~= "" then text(x + (w + 4) / D.sx, y, unit, D.unit, c.mute) end
end

---------------------------------------------------------------------------
-- Einstellungen
---------------------------------------------------------------------------
local THEMES = { { "@i18n(config.auto)@", 0 }, { "@i18n(config.dark)@", 1 }, { "@i18n(config.light)@", 2 } }

local function addSource(w, label, key)
  return form.addSourceField(form.addLine(label), nil, function() return w[key] end, function(v) w[key] = v end)
end

local function addNumber(w, label, key, min, max, suffix, default, decimals)
  local f = form.addNumberField(form.addLine(label), nil, min, max,
    function() return w[key] end, function(v) w[key] = v; lcd.invalidate() end)
  if f then
    if decimals then pcall(function() f:decimals(decimals) end) end
    if suffix then pcall(function() f:suffix(suffix) end) end
    if default then pcall(function() f:default(default) end) end
  end
  return f
end

local function addChoice(label, list, get, set)
  form.addChoiceField(form.addLine(label), nil, list, get, function(v) set(v); lcd.invalidate() end)
end

---------------------------------------------------------------------------
-- Flugphasen: Name kommt aus Ethos, das Symbol wird über Stichworte zugeordnet
---------------------------------------------------------------------------
local PHASE_WORDS = {
  { "landung", { "land", "butter", "brems", "crow" } },
  { "thermik", { "therm", "kreis" } },
  { "speed",   { "speed", "schnell", "race" } },
  { "cruise",  { "cruise", "streck", "reise", "dist" } },
  { "power",   { "power", "motor" } },
  { "motor",   { "start", "steig", "climb", "launch" } },
}
-- Farbe je Symbol (Schlüssel aus PAL); "motor" ist die Startphase
local PHASE_COLOR = { thermik = "phase", cruise = "phase", motor = "motor", speed = "speed",
                      landung = "land", power = "power", normal = "idle" }
local phaseKinds = {}
local function phaseKind(name)
  local k = phaseKinds[name]
  if k then return k end
  k = "normal"
  local low = string.lower(name)
  for _, e in ipairs(PHASE_WORDS) do
    for _, word in ipairs(e[2]) do
      if k == "normal" and string.find(low, word, 1, true) then k = e[1] end
    end
  end
  phaseKinds[name] = k
  return k
end

local phaseSrc
local function currentPhase()
  if phaseSrc == nil then
    local ok, src = pcall(system.getSource, { category = CATEGORY_FLIGHT, member = FLIGHT_CURRENT_MODE })
    phaseSrc = ok and src or false
  end
  if phaseSrc then
    local ok, n = pcall(function() return phaseSrc:stringValue() end)
    if ok and n and n ~= "" and n ~= "---" then return n end
  end
  return "Normal"
end

local phaseMasks = {}
local function phaseMask(name)
  local key = (D.compact and "c_" or "b_") .. name
  local m = phaseMasks[key]
  if m == nil then
    local ok, r = pcall(lcd.loadMask, DIR .. "phasen/" .. key .. ".png")
    m = ok and r or false
    phaseMasks[key] = m
  end
  return m
end

local function stamp(name, x, y, col)
  local m = phaseMask(name)
  if m then
    lcd.color(col)
    lcd.drawMask(X(x), Y(y), m)
  end
end

-- Dreht nur, wenn der Motor wirklich läuft
local function propeller(running, col)
  stamp("power_p" .. (running and math.floor(now() * 10) % 4 or 0), 618, 344, col)
end

---------------------------------------------------------------------------
-- Warnmelder an der Stelle des Barogramms, höchstens drei nebeneinander
---------------------------------------------------------------------------
local PLATE_MAX = 3
local BIG_ONE, BIG_VAL, BIG_LAB = { 56, 38 }, { 38, 30, 24 }, { 22, 18 }
local SMALL_ONE, SMALL_VAL, SMALL_LAB = { 38, 30 }, { 24 }, { 15 }

local function paintPlate(p, x, y, w, h, single, c)
  local fill, ink = c.okSig, c.okText
  if p.lv == 1 then fill, ink = c.warnSig, c.black
  elseif p.lv == 2 then fill, ink = c.badSig, c.white end
  lcd.color(fill)
  lcd.drawFilledRectangle(x, y, w, h)
  local xm, room = x + w // 2, w - X(16)
  if single then
    caps(xm, y + h // 2, p.label .. " " .. p.val, D.compact and SMALL_ONE or BIG_ONE, room, ink)
  else
    caps(xm, y + h * 0.28, p.label, D.compact and SMALL_LAB or BIG_LAB, room, ink)
    caps(xm, y + h * 0.66, p.val, D.compact and SMALL_VAL or BIG_VAL, room, ink)
  end
end

local function paintPlates(list, n, y, h, c)
  local w = (400 - 6 * (n + 1)) / n
  local y0, y1 = Y(y), Y(y + h)
  for i = 1, n do
    local x0 = X(406 + (i - 1) * (w + 6))
    paintPlate(list[i], x0, y0, X(406 + (i - 1) * (w + 6) + w) - x0, y1 - y0, n == 1, c)
  end
end

-- Schleppkupplung: Seil zwischen Segler und Schlepper, offen = getrennt
local function paintHook(open, c)
  stamp("seil_segler", 102, 303, c.fg)
  stamp("seil_schlepp", 102, 303, open and c.mute or c.fg)
  if open then stamp("seil_auf", 102, 303, c.motor) else stamp("seil_zu", 102, 303, c.up) end
end

-- Uhrzeit als Kapsel: Rahmen und Uhrenfeld gedämpft, Ziffern hell. Die Zeiger gehen mit
-- (Minuten in 5er-, Stunden in halben Schritten).
local function paintClock(c)
  local s = dateStr("%H:%M")
  stamp("uhr_kapsel", 14, 424, c.mute)
  local h, m = tonumber(string.sub(s, 1, 2)), tonumber(string.sub(s, 4, 5))
  if h and m then
    stamp("uhr_h" .. (h % 12 * 2 + m // 30), 14, 424, c.panel)
    stamp("uhr_m" .. m // 5, 14, 424, c.panel)
  end
  number(D.compact and 53 or 72, 462, s, D.n.sum, c.fg)
end

local function phaseTitle(name, col)
  -- größte Schrift, in die der Name passt
  local fonts = D.compact and { FONT_S_BOLD, FONT_XS_BOLD } or { FONT_L_BOLD, FONT_STD_BOLD, FONT_S_BOLD }
  local font = fonts[#fonts]
  for _, f in ipairs(fonts) do
    lcd.font(f)
    if lcd.getTextSize(name) <= 168 * D.sx then font = f break end
  end
  text(618, 328, name, font, col)
end

local function paintPhase(name, running, locked, c)
  local kind = phaseKind(name)
  local power = kind == "power"
  local head = c[PHASE_COLOR[kind]]
  local headText = kind == "normal" and c.fg or c.ink
  rect(604, 340, 196, 140, c.tile)
  rect(604, 300, 196, 40, head)
  phaseTitle(name, headText)
  if power and locked then              -- Phase will Motor, aber er ist gesperrt
    propeller(false, c.idle)
    stamp("lock", 618, 344, c.fg)
    text(702, 472, "@i18n(flight.motor_locked)@", D.unit, c.fg, CENTERED)
  elseif power then
    propeller(running, running and c.fg or c.mute)
    if running then stamp("power_a", 618, 344, c.power) end
  else
    stamp(kind .. "_a", 618, 344, kind == "normal" and c.phase or head)
    stamp(kind .. "_w", 618, 344, c.fg)
  end
end

-- Klapptriebwerk: Segler von vorn, Impeller als Ring auf kurzem Arm. Der Ring steht
-- immer gleich hoch, den Zustand zeigt die Farbe: orange mit Pfeil = fährt, grün = bereit,
-- weiß mit kreisenden Bögen = läuft.
-- pos = 0 (drin) ... 1 (draußen), move = 1 fährt aus, -1 fährt ein, 0 steht
local ENGINE_Y = 67                     -- Mitte des Rings in der Kachel
local function paintEngine(name, e, c)
  local kind = phaseKind(name)
  local warn = e.run and e.pos < 0.98
  if warn then c = c.full end
  -- Nur die Warnung färbt die ganze Kachel; "läuft" zeigen Drehung, Bögen und Farbe
  local bg   = warn and c.badSig or c.tile
  local fg   = warn and c.white or c.fg
  rect(604, 340, 196, 140, bg)
  if warn then
    rect(604, 300, 196, 40, c.black)
    phaseTitle(name, c.warnSig)
  else
    rect(604, 300, 196, 40, c[PHASE_COLOR[kind]])
    phaseTitle(name, kind == "normal" and c.fg or c.ink)
  end
  local k  = D.compact and 0.66 or 1
  local x0 = X(604) + (D.compact and 31 or 0)
  local y0 = Y(340)
  local function put(mask, x, y, col)
    local m = phaseMask(mask)
    if m then lcd.color(col); lcd.drawMask(math.floor(x0 + x * k + 0.5), math.floor(y0 + y * k + 0.5), m) end
  end
  if e.pos > 0 or warn then
    local cy  = ENGINE_Y
    local arm = (warn and fg) or (e.move ~= 0 and c.motor) or c.up
    local col = e.run and fg or arm
    local w   = math.max(3, math.floor(6 * k + 0.5))
    lcd.color(arm)
    lcd.drawFilledRectangle(math.floor(x0 + 98 * k - w / 2 + 0.5), math.floor(y0 + (cy + 25) * k), w, math.ceil(12 * k))
    put("ring", 98 - 31, cy - 31, col)
    if e.run and not warn then put("bogen" .. math.floor(now() * 10) % 6, 98 - 38, cy - 38, c.power) end
    if e.move ~= 0 and not warn then
      local off = 4 - math.floor(now() * 10) % 5 * 2        -- wandert in Fahrtrichtung
      put(e.move > 0 and "pfeil_auf" or "pfeil_ab", 140 - 13, cy - 9 + off * e.move, c.motor)
    end
  end
  put("flieger", 0, 0, fg)
  if warn then put("achtung", 158, 8, c.white)
  elseif e.locked and e.pos == 0 then stamp("lock", 618, D.compact and 336 or 328, fg) end
end

---------------------------------------------------------------------------
-- WIDGET 1: Flug
---------------------------------------------------------------------------
local flight = {}
local SRC_KEYS = { "vario", "alt", "speed", "dist", "akku", "cell", "motor" }
local DEMO_AUTO, DEMO_MANUAL = 1, 2
local GREEN_DEF, RED_DEF = 2, -10       -- Zehntel m/s
local DRIVE_NONE, DRIVE_MOTOR, DRIVE_FOLD = 0, 1, 2
local DIR_ABOVE, DIR_BELOW, DIR_BOTH = 0, 1, 2   -- Quelle gilt als "an" über / unter dem Wert / in beide Richtungen

local function namedSource(name)
  local ok, src = pcall(system.getSource, name)
  return ok and src or nil
end

local function gyroAxis(member)          -- 0 = Gyro X, 1 = Gyro Y
  local ok, src = pcall(system.getSource, { category = CATEGORY_GYRO, member = member })
  return ok and src or nil
end

function flight.create()
  return {
    theme = 0, reserve = 30, motorOn = 0, demo = 0, green = GREEN_DEF, red = RED_DEF,
    state = "ground", startT = 0, landT = 0, last = now(), lastPaint = 0,
    motorRun = false, motorSec = 0, flightSec = 0, starts = 0, varioF = 0,
    baro = {}, baroT = -10,
    demoV = gyroAxis(1), demoS = gyroAxis(0),
    drive = DRIVE_MOTOR, gps = 1, foldTime = 30, foldTimeIn = 30, foldPos = nil, foldMove = 0,
    rxSrc = namedSource("RxBatt"), sigSrc = namedSource("RSSI"),
    gyroDir = DIR_ABOVE, gyroOn = 0, hookDir = DIR_ABOVE,
    cellWarn = 0, cellBad = 0, rxWarn = 0, rxBad = 0,
    plates = {}, plateN = 0, hold = {}, redOn = {}, grey = 0, greyT = -1000, evalT = now(),
  }
end

local function flightRecord(w, tEnd)
  return {
    datum = w.datum, zeit = w.zeit, dauer = tEnd - w.t0,
    maxh = w.maxh, maxv = w.maxv, steig = w.bestClimb, motor = w.motorSec,
    starts = w.starts, akku0 = w.akku0, akku1 = w.akkuLast,
  }
end

-- Mehrere Flug-Widgets im selben Modell sollen denselben Flug nur einmal speichern
local savedFile, savedT0
local function finishFlight(w, tEnd)
  local file = w.logFile
  if savedFile ~= file or math.abs(savedT0 - w.t0) >= 5 then
    if not appendFlight(file, flightRecord(w, tEnd)) then return end
    savedFile, savedT0 = file, w.t0
  end
  clearPending(file)
end

-- Alle 10 s im Flug und einmal kurz nach dem Aufsetzen. Danach ruht die Karte,
-- damit das Ausschalten nicht mitten in einen Schreibvorgang fällt.
local function keepPending(w, t)
  if savedFile == w.logFile and math.abs(savedT0 - w.t0) < 5 then return end
  if w.landT >= 2 then
    if w.pendLand then return end
    w.pendLand = true
  else
    w.pendLand = false
    if t - w.pendT < PEND_DT then return end
  end
  local p = pending[w.logFile]
  if p == nil or (p and math.abs(p.t0 - w.t0) >= 5) then recoverPending(w.logFile) end
  w.pendT = t
  writePending(w.logFile, flightRecord(w, t - w.landT), t, w.t0)
end

-- Stellung des Klapptriebwerks aus Signal und Fahrzeit schätzen
local function moveFold(o, out, dt, timeOut, timeIn)
  local target = out and 1 or 0
  if o.foldPos == nil then o.foldPos = target end
  local step = dt / math.max(0.1, out and timeOut or timeIn)
  if o.foldPos < target then o.foldPos, o.foldMove = math.min(target, o.foldPos + step), 1
  elseif o.foldPos > target then o.foldPos, o.foldMove = math.max(target, o.foldPos - step), -1
  else o.foldMove = 0 end
end

-- Barogramm: Ringpuffer mit Höhe und Zustand (up / down / flat / motor)
local function recordBaro(w, t, alt, run)
  if alt == nil or t - w.baroT < BARO_DT then return end
  w.baroT = t
  local b = w.baro
  local prev = b[#b]
  local kind = "flat"
  if run then kind = "motor"
  elseif prev and alt > prev.h + 0.1 then kind = "up"
  elseif prev and alt < prev.h - 0.1 then kind = "down" end
  b[#b + 1] = { h = alt, k = kind }
  if #b > BARO_N then table.remove(b, 1) end
end

-- Ist die Quelle "an"? nil, wenn keine gewählt ist
local function isOn(src, dir, limit)
  local v = sval(src)
  if v == nil then return nil end
  if dir == DIR_BELOW then return v < limit end
  if dir == DIR_BOTH then return math.abs(v) > limit end
  return v > limit
end

-- Was der Bildschirm zeigt: im echten Flug immer die echten Werte
local function shown(w)
  if w.demo ~= 0 and w.demoState and w.state ~= "air" then return w.demoState, true end
  return w, false
end

-- Bedingung mit Haltezeit, damit ein kurzer Spannungseinbruch nicht blinkt
local function held(w, id, cond, dt, time)
  local h = w.hold[id]
  if h == nil then h = { on = false, t = 0 }; w.hold[id] = h end
  if cond == h.on then h.t = 0
  else
    h.t = h.t + dt
    if h.t >= time then h.on, h.t = cond, 0 end
  end
  return h.on
end

-- Spannung gegen zwei Grenzwerte: 0 = gut, 1 = gelb, 2 = rot. Grenzwert 0 = aus
local function voltLevel(w, v, idWarn, idBad, warn, bad, dt)
  if v == nil then
    held(w, idWarn, false, dt, 0)
    held(w, idBad, false, dt, 0)
    return 0
  end
  local isWarn = held(w, idWarn, warn > 0 and v < warn, dt, HOLD_TIME)
  local isBad  = held(w, idBad, bad > 0 and v < bad, dt, HOLD_TIME)
  return isBad and 2 or isWarn and 1 or 0
end

-- Melder in der Reihenfolge ihrer Wichtigkeit; lv 2 = rot, 1 = gelb, 0 = in Ordnung
local cand, candN = {}, 0
local function addPlate(id, label, val, lv)
  candN = candN + 1
  local p = cand[candN]
  if p == nil then p = {}; cand[candN] = p end
  p.id, p.label, p.val, p.lv = id, label, val, lv
end

local function updatePlates(w, t)
  local dt = t - w.evalT
  w.evalT = t
  if dt < 0 or dt > 2 then dt = 0 end
  local d, demo = shown(w)
  local ground = d.ground or (not demo and w.state ~= "air")
  candN = 0

  if w.drive == DRIVE_FOLD and d.motorRun and (d.foldPos or 0) < 0.98 then
    addPlate("fold", "@i18n(plate.impeller)@", "@i18n(plate.motor_off)@", 2)
  end
  w.gyro = isOn(w.gyroSrc, w.gyroDir, w.gyroOn)
  w.hookOpen = isOn(w.hookSrc, w.hookDir, 0)
  local early = ground or (demo and d.flightSec or t - (w.t0 or t)) < GYRO_TIME
  if w.gyro and early then addPlate("gyro", "@i18n(plate.gyro)@", "@i18n(plate.on)@", 2)
  elseif w.gyro == false and ground then addPlate("gyro", "@i18n(plate.gyro)@", "@i18n(plate.off)@", 0) end

  -- Telemetrie im Flug weg. Der Flug endet nach 15 s ohne Daten, die Warnung bleibt noch stehen
  local silent = w.v == nil and w.h == nil and w.spd == nil and w.cellV == nil and w.rx == nil
  if not silent then w.lostT = nil
  elseif w.state == "air" and w.lostT == nil then w.lostT = t end
  if w.lostT and not demo and t - w.lostT >= 1 and t - w.lostT < LOST_SHOW then
    addPlate("lost", "@i18n(plate.telemetry)@", "@i18n(plate.lost)@", 2)
  end

  if ground and w.drive ~= DRIVE_NONE then
    if d.armed then addPlate("armed", "@i18n(plate.motor)@", "@i18n(plate.armed)@", 1)
    elseif d.armed == false then addPlate("armed", "@i18n(plate.motor)@", "@i18n(plate.locked)@", 0) end
  end

  w.cellLv = voltLevel(w, d.cellV, "cw", "cb", w.cellWarn / 100, w.cellBad / 100, dt)
  if w.cellLv > 0 then
    addPlate("cell", "@i18n(plate.cell)@", comma(string.format("%.2f", d.cellV)) .. " V", w.cellLv)
  end
  if w.drive ~= DRIVE_NONE and d.pct then
    local over = d.pct - (w.reserve or 30)
    if over <= 10 then addPlate("batt", "@i18n(plate.battery)@", fmtInt(d.pct) .. " %", over <= 0 and 2 or 1) end
  end
  w.rxLv = voltLevel(w, d.rx, "rw", "rb", w.rxWarn / 10, w.rxBad / 10, dt)
  if w.rxLv > 0 then
    addPlate("rx", "@i18n(plate.receiver)@", comma(string.format("%.1f", d.rx)) .. " V", w.rxLv)
  end
  -- Rot vor Gelb vor "in Ordnung"
  local n, red, yellow = 0, false, false
  for lv = 2, 0, -1 do
    for i = 1, candN do
      local q = cand[i]
      if q.lv == lv then
        if lv == 2 then red = true elseif lv == 1 then yellow = true end
        -- "Motor scharf" bekommt immer einen Platz, auch neben drei roten Meldern
        local must = n == PLATE_MAX and q.id == "armed" and lv == 1
        if n < PLATE_MAX or must then
          if not must then n = n + 1 end
          local p = w.plates[n]
          if p == nil then p = {}; w.plates[n] = p end
          p.label, p.val, p.lv = q.label, q.val, q.lv
        end
      end
    end
  end
  w.plateN = n

  -- Entfärben: am Boden solange die Warnung steht, im Flug nur kurz nach einer neuen roten
  local on = w.redOn
  for k in pairs(on) do on[k] = false end
  for i = 1, candN do
    local q = cand[i]
    if q.lv == 2 then
      if not w.redWas or not w.redWas[q.id] then w.greyT = t end
      on[q.id] = true
    end
  end
  w.redWas, w.redOn = on, w.redWas or {}
  if red and ground then w.greyT = t end
  if red and t - w.greyT < GREY_TIME then w.grey = 2
  elseif yellow and ground and not red then w.grey = 1
  else w.grey = 0 end
end

local demoStep
function flight.wakeup(w)
  local t = now()
  local dt = t - w.last
  w.last = t
  if dt < 0 or dt > 2 then dt = 0 end

  local v, alt = sval(w.vario), sval(w.alt)
  local spd = nil
  if w.gps == 1 then spd = sval(w.speed) end
  w.v, w.h, w.spd = v, alt, spd
  w.dst, w.pct, w.cellV = sval(w.dist), sval(w.akku), sval(w.cell)
  if w.pct then w.akkuLast = w.pct end
  local a = sval(w.armedSrc)
  if a == nil then w.armed = nil else w.armed = a > 0 end
  local m = sval(w.motor)
  local run = m ~= nil and m > (w.motorOn or 0)
  if w.drive == DRIVE_NONE then run, w.armed = false, nil end
  if w.drive == DRIVE_FOLD then
    local f = sval(w.foldSrc)
    moveFold(w, f ~= nil and f > 0, dt, w.foldTime / 10, w.foldTimeIn / 10)
  end
  w.rx, w.sig = sval(w.rxSrc), sval(w.sigSrc)
  if w.sigSrc and w.sigUnit == nil then
    local ok, u = pcall(function() return w.sigSrc:stringUnit() end)
    w.sigUnit = ok and u ~= "" and u or "%"
  end

  if w.state == "ground" then
    if t - (w.checkT or -10) >= 5 or t < w.checkT then
      w.checkT = t
      checkPending(modelFile(), t)
    end
    -- Höhe zählt relativ zum tiefsten Punkt am Boden, sonst gäbe es nach einer
    -- Landung am Hang (über Starthöhe) sofort wieder einen neuen Flug
    if alt and (w.baseAlt == nil or alt < w.baseAlt) then w.baseAlt = alt end
    if (spd and spd > START_SPEED) or (alt and alt > w.baseAlt + START_ALT) then
      if w.startT == 0 then             -- Startphase beginnt: Motorzeit ab hier mitzählen
        w.preMotor, w.preStarts = 0, run and 1 or 0
      elseif run then
        w.preMotor = w.preMotor + dt
        if not w.motorRun then w.preStarts = w.preStarts + 1 end
      end
      w.startT = w.startT + math.max(dt, 0.001)
      if w.startT >= START_TIME then
        w.state, w.landT = "air", 0
        w.t0 = t - w.startT
        w.logFile, w.pendT, w.pendLand = modelFile(), t, false
        w.maxh, w.maxv, w.bestClimb, w.varioF = nil, nil, nil, 0
        w.motorSec, w.starts = w.preMotor, w.preStarts
        w.datum, w.zeit = dateStr("%Y-%m-%d"), dateStr("%H:%M")
        w.akku0, w.akkuLast = w.pct, w.pct
      end
    else
      w.startT = 0
    end
  else
    if run then
      w.motorSec = w.motorSec + dt
      if not w.motorRun then w.starts = w.starts + 1 end
    end
  end

  if w.state == "air" then
    if alt and (w.maxh == nil or alt > w.maxh) then w.maxh = alt end
    if spd and (w.maxv == nil or spd > w.maxv) then w.maxv = spd end
    if v then
      w.varioF = w.varioF + VARIO_ALPHA * (v - w.varioF)
      if w.bestClimb == nil or w.varioF > w.bestClimb then w.bestClimb = w.varioF end
    end
    if w.akku0 == nil then w.akku0 = w.pct end

    local lost  = alt == nil and spd == nil
    local still, need = false, LAND_TIME
    if spd ~= nil then
      still = spd < LAND_SPEED and (v == nil or math.abs(v) < 0.5)
    elseif alt ~= nil then
      -- Ohne Speed: Höhe bleibt lange praktisch gleich, am Hang wird länger gewartet
      if w.landT == 0 then w.qLow, w.qHigh = alt, alt end
      w.qLow, w.qHigh = math.min(w.qLow, alt), math.max(w.qHigh, alt)
      still = w.qHigh - w.qLow < QUIET_RANGE and (v == nil or math.abs(v) < 0.5) and not run
      need = alt < (w.baseAlt or 0) + START_ALT and QUIET_LOW or QUIET_HIGH
    end
    if lost or still then
      w.landT = w.landT + math.max(dt, 0.001)
      if w.landT >= need then
        finishFlight(w, t - w.landT)
        w.state, w.startT, w.baseAlt = "ground", 0, alt
      end
    else
      w.landT = 0
    end
    if w.state == "air" then keepPending(w, t) end
  end
  w.motorRun = run
  if w.state == "air" then w.flightSec = t - w.t0 - w.landT end
  w.motorTime, w.flightTime = sval(w.motorTimer), sval(w.flightTimer)
  recordBaro(w, t, alt, run)
  if w.demo ~= 0 then demoStep(w, t, dt) end

  if t - w.lastPaint >= PAINT_DT or t < w.lastPaint then
    w.lastPaint = t
    updatePlates(w, t)
    lcd.invalidate()
  end
end

---------------------------------------------------------------------------
-- Demo: kleiner Flugsimulator, in die CSV gelangt davon nichts.
--   Auto:    Rundflug in Schleife, alles simuliert (auch Phase und Motor), nur die Motorfreigabe ist echt
--   Manuell: Flugphase, Motor und Motorsperre sind echt, geflogen wird durch
--            Kippen des Senders (Gyro) oder mit einer frei gewählten Quelle
---------------------------------------------------------------------------
local DEMO_LOOP = 95      -- s: Dauer des automatischen Rundflugs

-- Achse als -1 ... +1 mit kleiner Totzone
local function axis(src)
  if src == nil then return 0 end
  local ok, v, m = pcall(function() return src:value(), src:maximum() end)
  if not ok or type(v) ~= "number" or type(m) ~= "number" or m <= 0 then return 0 end
  v = math.max(-1, math.min(1, v / m))
  if math.abs(v) < 0.06 then return 0 end
  return (v > 0 and v - 0.06 or v + 0.06) / 0.94
end

-- Automatischer Rundflug: Vario, Speed, Phase, Motor an, scharf
local function autoPilot(t)
  local wave = math.sin(t * 0.8)
  if t < 4 then return 0, 0, "@i18n(phase.thermal)@", false, false end
  if t < 9 then return 0, 0, "@i18n(phase.power)@", false, true end                   -- am Boden, scharf
  if t < 24 then return 4.5 + wave, 60 + 8 * wave, "@i18n(phase.power)@", true, true end
  if t < 38 then return -0.7 + 0.2 * wave, 75 + 5 * wave, "@i18n(phase.cruise)@", false, true end
  if t < 54 then return 2.5 + 1.5 * wave, 52 + 6 * wave, "@i18n(phase.thermal)@", false, true end
  if t < 63 then return -4.5, 135 + 10 * wave, "@i18n(config.speed)@", false, true end
  return -3, 60 + 5 * wave, "@i18n(phase.landing)@", false, t < 70
end

local function demoReset(d)
  d.maxh, d.maxv, d.pct = 0, 0, 100
  d.motorSec, d.flightSec, d.starts = 0, 0, 0
  d.bestClimb = 0
  d.x, d.y, d.heading = 0, 0, 0
end

function demoStep(w, t, dt)
  local d = w.demoState
  if d == nil then
    d = { h = 0, v = 0, spd = 0, ground = true, baro = {}, baroT = -10, t0 = t }
    demoReset(d)
    w.demoState = d
  end
  local v, spd, run
  if w.demo == DEMO_MANUAL then
    v, spd = 6 * axis(w.demoV), math.max(25, 75 + 70 * axis(w.demoS))
    run, d.phase, d.armed = w.motorRun, nil, w.armed
    d.foldPos, d.foldMove = w.foldPos, w.foldMove
  else
    local lt = t - d.t0
    if lt >= DEMO_LOOP and d.ground then d.t0, lt = t, 0 end
    v, spd, d.phase, run, d.armed = autoPilot(lt)
    if w.drive == DRIVE_NONE then
      run, d.armed = false, nil
      if d.phase == "@i18n(phase.power)@" then d.phase = "@i18n(phase.launch)@" end
    end
    -- Scharf/gesperrt ist sicherheitsrelevant: mit gewählter Quelle immer der echte
    -- Zustand, ohne Quelle höchstens "scharf", nie ein erfundenes "gesperrt"
    if w.drive ~= DRIVE_NONE then
      if w.armedSrc then
        d.armed = w.armed
        if d.armed == false then run = false end
      elseif not d.armed then d.armed = nil end
    end
    moveFold(d, lt >= 4 and lt < 24, dt, w.foldTime / 10, w.foldTimeIn / 10)
  end
  if d.h <= 0 and v <= 0.3 then v, spd = 0, 0 end            -- steht am Boden

  local k = math.min(1, dt * 3)                              -- träge wie ein echtes Modell
  d.v = d.v + (v - d.v) * k
  d.spd = d.spd + (spd - d.spd) * k
  d.h = d.h + d.v * dt
  if d.h <= 0 then
    d.h, d.v = 0, math.max(0, d.v)
    if v <= 0.3 then d.ground = true end
  elseif d.ground and d.h > 0.5 then
    d.ground = false
    demoReset(d)
    if run then d.starts = 1 end
  end
  if d.ground and spd == 0 and d.spd < 1 then d.spd = 0 end

  if run and not d.motorRun and not d.ground then d.starts = d.starts + 1 end
  d.motorRun = run
  if run and not d.ground then
    d.motorSec = d.motorSec + dt
    d.pct = math.max(0, d.pct - 2 * dt)
  elseif not d.ground and w.demo == DEMO_AUTO then
    d.pct = math.max(0, d.pct - 0.7 * dt)     -- damit auch die Warnfarben zu sehen sind
  end
  d.cellV = 3.45 + 0.0072 * d.pct - (run and 0.08 or 0)

  if not d.ground then
    d.flightSec = d.flightSec + dt
    d.heading = d.heading + 0.12 * dt
    d.x = d.x + math.cos(d.heading) * d.spd / 3.6 * dt
    d.y = d.y + math.sin(d.heading) * d.spd / 3.6 * dt
    d.maxh, d.maxv = math.max(d.maxh, d.h), math.max(d.maxv, d.spd)
  end
  if not d.ground then d.bestClimb = math.max(d.bestClimb, d.v) end
  d.rx  = w.rx or 7.9
  d.sig = w.sig or 92 + 4 * math.sin(t * 0.3)
  d.dst = math.sqrt(d.x * d.x + d.y * d.y)
  recordBaro(d, t, d.h, run and not d.ground)
end

-- Farbzone mit kleiner Hysterese, damit das Feld an der Schwelle nicht flackert
local function varioZone(w, v)
  if v == nil then w.zone = nil return nil end
  local g, r = (w.green or GREEN_DEF) / 10, (w.red or RED_DEF) / 10
  if w.zone == "up" and v > g - 0.1 then return "up" end
  if w.zone == "down" and v < r + 0.1 then return "down" end
  w.zone = (v >= g and "up") or (v <= r and "down") or nil
  return w.zone
end

local function paintBaro(b, c, yt, yb)
  local n = #b
  local x0, x1 = 400, 800
  rect(x0, yb, x1 - x0, 2, c.line)
  if n < 2 then return end
  local lo, hi = 0, 50
  for i = 1, n do
    local h = b[i].h
    if h > hi then hi = h end
    if h < lo then lo = h end
  end
  local top, base = Y(yt), Y(yb)
  local k = (base - top) / (hi - lo)
  local thick = D.compact and 3 or 4
  local step = (x1 - x0) / (BARO_N - 1)
  local floor, bar, setColor = math.floor, lcd.drawFilledRectangle, lcd.color
  local first = X(x1 - (n - 1) * step)
  local xa, kind, colL, colF = first
  local dx = step * D.sx
  local prev = base - floor((b[1].h - lo) * k)
  for i = 2, n do
    local p = b[i]
    local xe = first + floor((i - 1) * dx + 0.5)
    local y = base - floor((p.h - lo) * k)
    local ya, yh = prev, y - prev
    if yh < 0 then ya, yh = y, -yh end
    yh = yh + thick
    if p.k ~= kind then kind = p.k; colL, colF = c[kind], c[kind .. "Fill"] end
    setColor(colF)
    if base > ya + yh then bar(xa, ya + yh, xe - xa, base - ya - yh) end
    setColor(colL)
    bar(xa, ya, xe - xa, yh)
    xa, prev = xe, y
  end
end

function flight.paint(w)
  setup()
  local c = colors(w.theme, w.grey)
  local full = c.full                   -- Werte mit Warnung behalten ihre Farbe
  local d, demo = shown(w)
  local N = D.n

  -- Flächen
  rect(400, 0, 400, 300, c.bg)
  rect(0, 300, 800, 180, c.panel)
  local zone = varioZone(w, d.v)
  if w.grey == 2 then zone = nil end    -- helle Fläche würde die Warnung übertönen
  local ink = zone and c.ink or c.fg
  rect(0, 0, 400, 300, zone and c[zone] or c.panel)

  -- Vario: Band -5 ... +5 und Zahl
  rect(18, 25, 44, 250, zone and c[zone .. "Band"] or c.neutralBand)
  if d.v then
    local h = 25 * math.min(5, math.abs(d.v))
    rect(18, d.v >= 0 and 150 - h or 150, 44, h, ink)
  end
  lcd.color(ink)
  for i = -5, 5 do
    lcd.drawFilledRectangle(X(62), Y(150 - i * 25) - 1, i % 2 == 0 and 14 or 8, 2)
    if i == -4 or i == -2 or i == 2 or i == 4 then
      text(82, 156 - i * 25, (i > 0 and "+" or "") .. i, D.label, ink)
    end
  end
  lcd.drawFilledRectangle(X(12), Y(150) - 1, X(72), 3)
  text(384, 34, "@i18n(flight.vario)@", D.label, ink, RIGHT)
  number(386, 200, fmtVario(d.v), N.vario, ink, true)
  text(384, 246, "m/s", D.row, ink, RIGHT)
  text(144, 246, "@i18n(flight.max)@", D.label, ink)
  number(186, 246, d.bestClimb and fmtVario(d.bestClimb) or "--", N.max, ink)

  -- Höhe, Max und Barogramm. Mit GPS stehen Speed und Distanz darunter,
  -- ohne GPS bekommen Höhe und Barogramm den ganzen Platz.
  local gps = w.gps == 1
  local ground = d.ground or (not demo and w.state ~= "air")
  if w.plateN > 0 then paintPlates(w.plates, w.plateN, gps and 128 or 192, gps and 76 or 98, full)
  elseif gps then paintBaro(d.baro, c, 134, 207)
  else paintBaro(d.baro, c, 178, 298) end
  text(424, 34, "@i18n(flight.altitude)@", D.label, c.mute)
  text(424, 58, "@i18n(flight.last3)@", D.unit, c.mute)
  text(424, 92, "@i18n(flight.max)@", D.label, c.mute)
  number(466, 92, fmtInt(d.maxh), N.max, c.fg)
  local alt, yAlt = fmtInt(d.h), gps and 112 or 140
  -- vierstellig kleiner, sonst stößt die Höhe an Max
  number(754, yAlt, alt, #alt > 3 and N.altLong or (gps and N.alt or N.altBig), c.fg, true)
  text(782, yAlt, "m", D.row, c.fg, RIGHT)
  if gps then
    text(424, 236, "@i18n(flight.speed)@", D.label, c.mute)
    valueUnit(424, 284, fmtInt(d.spd), "km/h", N.val, c.fg, c)
    local mw = number(592, 236, fmtInt(d.maxv), N.max, c.fg, true)
    text(586 - mw / D.sx, 236, "@i18n(flight.max)@", D.label, c.mute, RIGHT)
    text(620, 236, "@i18n(flight.distance)@", D.label, c.mute)
    valueUnit(620, 284, fmtInt(d.dst), "m", N.val, c.fg, c)
  end

  -- Unterer Bereich
  local reserve = w.reserve or 30
  local pc = c.fg
  if d.pct then
    if d.pct <= reserve then pc = full.badVal elseif d.pct <= reserve + 10 then pc = full.warnVal end
  end
  local function cell(x, y, label, val, unit, col, lcol)
    text(x, y, label, D.label, lcol or c.mute)
    valueUnit(x, y + 46, val, unit, N.val, col or c.fg, c)
  end
  -- Zeiten: gewählter Ethos-Timer, sonst eigene Zählung; die Auto-Demo zählt immer selbst
  local own = demo and w.demo == DEMO_AUTO
  local motorT  = not own and w.motorTime or d.motorSec
  local flightT = not own and w.flightTime or d.flightSec
  local fcol = flightT < 0 and c.bad or c.fg
  local rx   = d.rx and comma(string.format("%.1f", d.rx)) or "--"

  -- Links, bei jedem Modell gleich: Flugzeit und Uhrzeit
  text(18, 326, "@i18n(flight.time)@", D.label, c.mute)
  local ft = fmtMMSS(flightT)
  number(15, 404, ft, #ft > 5 and N.timeLong or N.time, fcol)
  paintClock(c)

  if w.hookOpen ~= nil then paintHook(w.hookOpen, c) end

  -- Mitte: Motor und Akku, ohne Motor bleibt der Platz frei
  if w.drive ~= DRIVE_NONE then
    local mc = d.motorRun and (w.grey == 2 and c.fg or c.warn) or nil
    cell(236, 326, "@i18n(flight.motor)@", fmtMMSS(motorT), "", mc or (motorT < 0 and c.bad) or nil, mc)
    if d.armed ~= nil then              -- Schild: gleiche Form, scharf laut, gesperrt leise
      stamp("pill", 298, 308, d.armed and (ground and full.warnSig or c.motor) or c.idle)
      stamp(d.armed and "@i18n(mask.armed)@" or "@i18n(mask.locked)@", 298, 308, d.armed and c.ink or c.fg)
    end
    cell(236, 414, "@i18n(flight.battery)@", fmtInt(d.pct), "%", pc)
    rect(298, 404, 98, 8, c.line)
    if d.pct then rect(298, 404, 0.98 * math.max(0, math.min(100, d.pct)), 8, pc) end
    rect(298 + 0.98 * reserve - 1, 400, 3, 16, c.fg)
  end

  -- Daneben, bei jedem Modell gleich: Zelle, Empfänger und Signal
  cell(430, 326, "@i18n(flight.cell)@", d.cellV and comma(string.format("%.2f", d.cellV)) or "--", "V",
    (w.cellLv == 2 and full.badVal) or (w.cellLv == 1 and full.warnVal) or nil)
  cell(430, 414, "@i18n(flight.receiver)@", rx, "V",
    (w.rxLv == 2 and full.badVal) or (w.rxLv == 1 and full.warnVal) or nil)
  if d.sig then text(590, 460, fmtInt(d.sig) .. " " .. (w.sigUnit or "%"), D.label, c.mute, RIGHT) end

  -- Rechts: Flugphase, beim Klapptriebwerk auch der Impeller
  local phase = d.phase or currentPhase()
  local pos = d.foldPos or 0
  if w.drive == DRIVE_FOLD and (pos > 0 or d.motorRun or phaseKind(phase) == "power") then
    paintEngine(phase, { pos = pos, move = d.foldMove or 0, run = d.motorRun, locked = d.armed == false }, c)
  else
    paintPhase(phase, d.motorRun, d.armed == false, c)
  end
  if demo then
    rect(112, 14, 152, 58, c.ink)
    text(188, 39, "@i18n(flight.demo)@", D.compact and FONT_S_BOLD or FONT_STD_BOLD, full.motor, CENTERED)
    text(188, 64, (w.demo == 2 and d.ground) and "@i18n(flight.tilt)@" or "@i18n(flight.not_real)@", D.unit, full.motor, CENTERED)
  end
end

function flight.configure(w)
  -- Felder, die zum gewählten Antrieb oder ohne GPS nicht passen, werden gesperrt
  local gpsF, motorF, foldF = {}, {}, {}
  local function update()
    local function set(list, on) for _, f in ipairs(list) do pcall(function() f:enable(on) end) end end
    set(gpsF, w.gps == 1)
    set(motorF, w.drive ~= DRIVE_NONE)
    set(foldF, w.drive == DRIVE_FOLD)
  end
  local function add(list, f) if f then list[#list + 1] = f end end

  addChoice("@i18n(config.drive)@", { { "@i18n(config.none)@", DRIVE_NONE }, { "@i18n(config.motor)@", DRIVE_MOTOR }, { "@i18n(config.retract)@", DRIVE_FOLD } },
    function() return w.drive end, function(v) w.drive = v; w.demoState = nil; update() end)
  addChoice("@i18n(config.gps)@", { { "@i18n(config.yes)@", 1 }, { "@i18n(config.no)@", 0 } },
    function() return w.gps end, function(v) w.gps = v; update() end)
  addSource(w, "@i18n(config.vario)@", "vario")
  addSource(w, "@i18n(config.altitude)@", "alt")
  add(gpsF, addSource(w, "@i18n(config.speed)@", "speed"))
  add(gpsF, addSource(w, "@i18n(config.distance)@", "dist"))
  addSource(w, "@i18n(config.flight_timer)@", "flightTimer")
  addSource(w, "@i18n(config.cell)@", "cell")
  addSource(w, "@i18n(config.receiver)@", "rxSrc")
  addSource(w, "@i18n(config.signal)@", "sigSrc")
  addNumber(w, "@i18n(config.cell_warn)@", "cellWarn", 0, 450, " V", 0, 2)
  addNumber(w, "@i18n(config.cell_bad)@", "cellBad", 0, 450, " V", 0, 2)
  addNumber(w, "@i18n(config.rx_warn)@", "rxWarn", 0, 130, " V", 0, 1)
  addNumber(w, "@i18n(config.rx_bad)@", "rxBad", 0, 130, " V", 0, 1)
  addSource(w, "@i18n(config.gyro)@", "gyroSrc")
  addChoice("@i18n(config.gyro_dir)@", { { "@i18n(config.above)@", DIR_ABOVE }, { "@i18n(config.below)@", DIR_BELOW }, { "@i18n(config.both)@", DIR_BOTH } },
    function() return w.gyroDir end, function(v) w.gyroDir = v end)
  addNumber(w, "@i18n(config.gyro_on)@", "gyroOn", -1024, 1024)
  addSource(w, "@i18n(config.hook)@", "hookSrc")
  addChoice("@i18n(config.hook_dir)@", { { "@i18n(config.above0)@", DIR_ABOVE }, { "@i18n(config.below0)@", DIR_BELOW } },
    function() return w.hookDir end, function(v) w.hookDir = v end)
  add(motorF, addSource(w, "@i18n(config.battery)@", "akku"))
  add(motorF, addNumber(w, "@i18n(config.reserve)@", "reserve", 0, 100, "%", 30))
  add(motorF, addSource(w, "@i18n(config.motor_source)@", "motor"))
  add(motorF, addNumber(w, "@i18n(config.motor_on)@", "motorOn", -1024, 1024))
  add(motorF, addSource(w, "@i18n(config.armed)@", "armedSrc"))
  add(motorF, addSource(w, "@i18n(config.motor_timer)@", "motorTimer"))
  add(foldF, addSource(w, "@i18n(config.extend)@", "foldSrc"))
  add(foldF, addNumber(w, "@i18n(config.time_out)@", "foldTime", 5, 300, " s", 30, 1))
  add(foldF, addNumber(w, "@i18n(config.time_in)@", "foldTimeIn", 5, 300, " s", 30, 1))
  addNumber(w, "@i18n(config.green)@", "green", 0, 50, " m/s", GREEN_DEF, 1)
  addNumber(w, "@i18n(config.red)@", "red", -50, 0, " m/s", RED_DEF, 1)
  addChoice("@i18n(config.colors)@", THEMES, function() return w.theme end, function(v) w.theme = v end)
  addChoice("@i18n(config.demo)@", { { "@i18n(config.off)@", 0 }, { "@i18n(config.auto)@", DEMO_AUTO }, { "@i18n(config.manual)@", DEMO_MANUAL } },
    function() return w.demo end, function(v) w.demo = v; w.demoState = nil end)
  addSource(w, "@i18n(config.demo_vario)@", "demoV")
  addSource(w, "@i18n(config.demo_speed)@", "demoS")
  update()
end

-- Reihenfolge nicht ändern: neue Werte immer hinten anhängen
function flight.read(w)
  for _, k in ipairs(SRC_KEYS) do w[k] = storage.read(k) end
  w.motorOn = storage.read("motorOn") or 0
  w.reserve = storage.read("reserve") or 30
  w.theme   = storage.read("theme") or 0
  local demo = storage.read("demo")      -- ältere Versionen haben true/false gespeichert
  w.demo    = (demo == true and DEMO_AUTO) or (type(demo) == "number" and demo) or 0
  w.green   = storage.read("green") or GREEN_DEF
  w.red     = storage.read("red") or RED_DEF
  w.armedSrc = storage.read("armed")
  w.demoV = storage.read("demoV") or gyroAxis(1)
  w.demoS = storage.read("demoS") or gyroAxis(0)
  w.motorTimer  = storage.read("motorTimer")
  w.flightTimer = storage.read("flightTimer")
  w.drive    = storage.read("drive") or DRIVE_MOTOR
  w.gps      = storage.read("gps") or 1
  w.foldSrc  = storage.read("foldSrc")
  w.foldTime = storage.read("foldTime") or 30
  w.rxSrc    = storage.read("rxSrc") or namedSource("RxBatt")
  w.sigSrc   = storage.read("sigSrc") or namedSource("RSSI")
  w.foldTimeIn = storage.read("foldTimeIn") or w.foldTime   -- ältere Versionen: eine Zeit für beides
  w.gyroSrc  = storage.read("gyroSrc")
  w.gyroDir  = storage.read("gyroDir") or DIR_ABOVE
  w.gyroOn   = storage.read("gyroOn") or 0
  w.hookSrc  = storage.read("hookSrc")
  w.hookDir  = storage.read("hookDir") or DIR_ABOVE
  w.cellWarn = storage.read("cellWarn") or 0
  w.cellBad  = storage.read("cellBad") or 0
  w.rxWarn   = storage.read("rxWarn") or 0
  w.rxBad    = storage.read("rxBad") or 0
end

function flight.write(w)
  for _, k in ipairs(SRC_KEYS) do storage.write(k, w[k]) end
  storage.write("motorOn", w.motorOn)
  storage.write("reserve", w.reserve)
  storage.write("theme", w.theme)
  storage.write("demo", w.demo)
  storage.write("green", w.green)
  storage.write("red", w.red)
  storage.write("armed", w.armedSrc)
  storage.write("demoV", w.demoV)
  storage.write("demoS", w.demoS)
  storage.write("motorTimer", w.motorTimer)
  storage.write("flightTimer", w.flightTimer)
  storage.write("drive", w.drive)
  storage.write("gps", w.gps)
  storage.write("foldSrc", w.foldSrc)
  storage.write("foldTime", w.foldTime)
  storage.write("rxSrc", w.rxSrc)
  storage.write("sigSrc", w.sigSrc)
  storage.write("foldTimeIn", w.foldTimeIn)
  storage.write("gyroSrc", w.gyroSrc)
  storage.write("gyroDir", w.gyroDir)
  storage.write("gyroOn", w.gyroOn)
  storage.write("hookSrc", w.hookSrc)
  storage.write("hookDir", w.hookDir)
  storage.write("cellWarn", w.cellWarn)
  storage.write("cellBad", w.cellBad)
  storage.write("rxWarn", w.rxWarn)
  storage.write("rxBad", w.rxBad)
end

---------------------------------------------------------------------------
-- WIDGET 2: Historie
---------------------------------------------------------------------------
local hist = {}
local ROWS = 8

local function newSum() return { n = 0, dauer = 0, motor = 0 } end

local function addToSum(s, r)
  s.n = s.n + 1
  s.dauer = s.dauer + (r.dauer or 0)
  s.motor = s.motor + (r.motor or 0)
  if r.maxh and (s.maxh == nil or r.maxh > s.maxh) then s.maxh = r.maxh end
  if r.maxv and (s.maxv == nil or r.maxv > s.maxv) then s.maxv = r.maxv end
  if r.steig and (s.steig == nil or r.steig > s.steig) then s.steig = r.steig end
  if r.dauer and (s.longest == nil or r.dauer > s.longest) then s.longest = r.dauer end
end

-- Ein Logbuch im Speicher für alle Historie-Widgets. Flüge bleiben als Textzeilen
-- liegen (rund 0,1 KB statt 1 KB je Flug), zerlegt werden nur die sichtbaren.
-- Lua hat auf dem Sender etwa 2 MB für alle Skripte zusammen.
local MAX_ROWS = 1000                    -- ältere Flüge zählen nur noch in den Summen
local book = { rows = {}, sum = newSum(), rev = 0, checkT = -1000 }

function hist.create()
  return { theme = 0, offset = 0 }
end

-- Neu laden, sobald das Modell wechselt oder die Datei sich ändert.
-- Lange Logbücher werden über mehrere Durchläufe verteilt eingelesen.
local function updateBook()
  local L = book.loader
  if L then
    for _ = 1, HIST_CHUNK do
      local line = L.f:read("l")         -- Ethos kennt file:lines() nicht
      if line == nil then
        L.f:close()
        if #L.rows > MAX_ROWS then
          L.rows = table.move(L.rows, #L.rows - MAX_ROWS + 1, #L.rows, 1, {})
        end
        book.rows, book.sum, book.loader = L.rows, L.sum, nil
        book.rev = book.rev + 1
        return
      end
      local r = parseFlight(line)
      if r then
        L.rows[#L.rows + 1] = line
        addToSum(L.sum, r)
        if #L.rows >= 2 * MAX_ROWS then
          L.rows = table.move(L.rows, MAX_ROWS + 1, #L.rows, 1, {})
        end
      end
    end
    return
  end
  local t = now()
  if t - book.checkT < HIST_CHECK and t >= book.checkT then return end
  book.checkT = t
  local file = modelFile()
  local size = fileSize(file)
  if file == book.file and size == book.size then return end
  if file ~= book.file then              -- anderes Modell: alte Flüge sofort weg
    book.rows, book.sum = {}, newSum()
    book.rev = book.rev + 1
  end
  book.file, book.size = file, size
  local f = io.open(file, "r")
  if f then book.loader = { f = f, rows = {}, sum = newSum() } end
end

function hist.wakeup(w)
  updateBook()
  if w.rev ~= book.rev then
    w.rev, w.offset = book.rev, 0
    lcd.invalidate()
  end
end

local function scroll(w, step)
  local maxOff = math.max(0, #book.rows - ROWS)
  local off = math.max(0, math.min(maxOff, w.offset + step))
  if off == w.offset then return false end
  w.offset = off
  lcd.invalidate()
  return true
end

function hist.event(w, category, value, x, y)
  if category == EVT_KEY then
    if value == KEY_ROTARY_RIGHT then return scroll(w, 1) end
    if value == KEY_ROTARY_LEFT then return scroll(w, -1) end
  elseif category == EVT_TOUCH then
    if value == TOUCH_START then
      w.touchY = y
    elseif value == TOUCH_MOVE and w.touchY and y then
      local rowH = 43 * D.sy
      local d = w.touchY - y
      if math.abs(d) >= rowH then
        local step = d > 0 and math.floor(d / rowH) or -math.floor(-d / rowH)
        w.touchY = w.touchY - step * rowH
        scroll(w, step)
        return true
      end
    elseif value == TOUCH_END then
      w.touchY = nil
    end
  end
  return false
end

function hist.paint(w)
  setup()
  local c, s = colors(w.theme), book.sum
  rect(0, 0, 800, 480, c.bg)

  -- Zusammenfassung
  rect(0, 0, 800, 92, c.panel)
  local function stat(x, label, val, unit, col)
    text(x, 30, label, D.label, c.mute)
    valueUnit(x, 76, val, unit, D.n.sum, col or c.fg, c)
  end
  stat(18,  "@i18n(history.flights)@", tostring(s.n), "")
  stat(104, "@i18n(flight.time)@", s.dauer < 360000 and fmtHMM(s.dauer) or fmtInt(s.dauer / 3600), "h")
  if s.motor < 3600 then stat(226, "@i18n(flight.motor)@", fmtMMSS(s.motor), "min")
  else stat(226, "@i18n(flight.motor)@", fmtHMM(s.motor), "h") end
  stat(388, "@i18n(history.best_alt)@", fmtInt(s.maxh), "m", c.best)
  stat(520, "@i18n(history.best_speed)@", fmtInt(s.maxv), "km/h", c.best)
  stat(656, "@i18n(flight.best_climb)@", s.steig and fmtVario(s.steig) or "--", "m/s", c.best)

  local n = #book.rows
  if n == 0 then
    text(400, 270, "@i18n(history.empty)@", FONT_L, c.fg, CENTERED)
    text(400, 306, "@i18n(history.empty_hint)@", D.row, c.mute, CENTERED)
    return
  end

  -- Tabelle: rechte Kanten der Zahlenspalten
  text(18, 120, "#", D.label, c.mute)
  text(66, 120, "@i18n(history.date)@", D.label, c.mute)
  for _, h in ipairs({ { 292, "@i18n(history.duration)@" }, { 378, "@i18n(history.altitude)@" }, { 456, "km/h" }, { 532, "m/s" },
                       { 610, "@i18n(flight.motor)@" }, { 654, "@i18n(history.starts)@" }, { 782, "@i18n(history.battery)@" } }) do
    text(h[1], 120, h[2], D.label, c.mute, RIGHT)
  end
  local F = D.row
  local function val(x, y, str, best)
    text(x, y, str, F, best and c.best or c.fg, RIGHT)
  end
  local year = dateStr("%Y")
  for i = 0, ROWS - 1 do
    local line = book.rows[n - w.offset - i]     -- neuester Flug oben
    local r = line and parseFlight(line)
    if not r then break end
    local y = 130 + i * 43
    rect(0, y, 800, 1, c.line)
    local ty = y + 30
    text(18, ty, tostring(r.nr or "-"), F, c.mute)
    -- Laufendes Jahr: Datum und Uhrzeit, frühere Jahre: Datum mit Jahr (für beides fehlt der Platz)
    local datum, zeit = r.datum or "", r.zeit or ""
    local jj, mm, tt = splitDate(datum)
    if jj == year then datum = string.format("@i18n(format.date)@", tt, mm)
    elseif jj then datum, zeit = string.format("@i18n(format.date_year)@", tt, mm, jj), "" end
    text(66, ty, datum, F, c.fg)
    lcd.font(F)
    local dw = lcd.getTextSize(datum .. " ")
    text(66 + dw / D.sx, ty, zeit, F, c.mute)
    val(292, ty, fmtMMSS(r.dauer), r.dauer == s.longest)
    val(378, ty, fmtInt(r.maxh), r.maxh == s.maxh)
    if r.maxh and s.maxh and s.maxh > 0 then
      rect(308, y + 37, 70 * r.maxh / s.maxh, 4, r.maxh == s.maxh and c.best or c.bar)
    end
    val(456, ty, fmtInt(r.maxv), r.maxv == s.maxv)
    val(532, ty, r.steig and fmtVario(r.steig) or "--", r.steig == s.steig)
    val(610, ty, fmtMMSS(r.motor))
    val(654, ty, tostring(r.starts or "-"))
    text(782, ty, r.akku1 and fmtInt(r.akku1) or "-", F, (r.akku1 and r.akku1 < 30) and c.bad or c.fg, RIGHT)
    text(744, ty, (r.akku0 and fmtInt(r.akku0) or "-") .. " →", F, c.mute, RIGHT)
  end
  if n > ROWS then
    local track = 344
    local thumb = math.max(24, track * ROWS / n)
    rect(794, 132, 5, track, c.line)
    rect(794, 132 + (track - thumb) * w.offset / (n - ROWS), 5, thumb, c.mute)
  end
end

function hist.configure(w)
  addChoice("@i18n(config.colors)@", THEMES, function() return w.theme end, function(v) w.theme = v end)
end
function hist.read(w)  w.theme = storage.read("theme") or 0 end
function hist.write(w) storage.write("theme", w.theme) end

---------------------------------------------------------------------------
-- Registrierung
---------------------------------------------------------------------------
-- Fehler abfangen und nach MAX_ERR Fehlern anhalten: Ein Skript, das bei jedem Bild
-- einen Fehler wirft, bremst den Sender und kann dessen Speicher füllen.
local MAX_ERR = 5
-- Achtung: wakeup und paint dürfen nichts zurückgeben, auch kein nil. Ethos räumt den
-- Rückgabewert nicht weg (26.2.1), nach wenigen Minuten ist der Lua-Speicher voll.
local function guard(o, name, onStop)
  local f = o[name]
  o[name] = function(w, ...)
    if w.stopped then
      if onStop then onStop(w) end
      return
    end
    local ok, a = pcall(f, w, ...)
    if ok then
      if name == "event" then return a end
      return
    end
    w.errors = (w.errors or 0) + 1
    print( "xmotorglider " .. name .. ": " .. tostring(a))
    if w.errors >= MAX_ERR then w.stopped = true; lcd.invalidate() end
  end
end

local function paintStopped(w)
  local wx, wy = lcd.getWindowSize()
  lcd.color(lcd.RGB(0, 24, 32))
  lcd.drawFilledRectangle(0, 0, wx, wy)
  lcd.color(lcd.RGB(255, 196, 59))
  lcd.font(FONT_L)
  lcd.drawText(wx // 2, wy // 2 - 30, "@i18n(error.stopped)@", CENTERED)
  lcd.font(FONT_S)
  lcd.drawText(wx // 2, wy // 2 + 10, "@i18n(error.hint)@", CENTERED)
end

local function init()
  for _, o in ipairs({ flight, hist }) do
    guard(o, "wakeup")
    guard(o, "paint", paintStopped)
  end
  guard(hist, "event")
  system.registerWidget({
    key = "xmgflug", name = "@i18n(widget.flight)@", title = false,
    create = flight.create, paint = flight.paint, wakeup = flight.wakeup,
    configure = flight.configure, read = flight.read, write = flight.write,
  })
  system.registerWidget({
    key = "xmghist", name = "@i18n(widget.history)@", title = false,
    create = hist.create, paint = hist.paint, wakeup = hist.wakeup, event = hist.event,
    configure = hist.configure, read = hist.read, write = hist.write,
  })
end

return { init = init }
