-- Modern UI's pictures: a picture laid out in design pixels (the mockups' pixels) and composed from
-- the game's own CGs, fills and text in the game's font, at `k` composed pixels a design pixel. The
-- cards and the quest drawer compose theirs at twice their size on the screen, so HD mode draws
-- them one to one. No picture of the game is in the mod: each layer names a part of a game CG.

local C = {}

local image, hud = rq.image, rq.hud
local floor, max, min, ceil, exp, sqrt = math.floor, math.max, math.min, math.ceil, math.exp,
  math.sqrt

local function r(v)
  return floor(v + 0.5)
end

-- ---- Glows and shadows, as the mockups' CSS draws them ----

-- erfc, Abramowitz and Stegun 7.1.26 (within 1.5e-7).
local function erfc(x)
  local neg = x < 0
  if neg then
    x = -x
  end
  local t = 1 / (1 + 0.3275911 * x)
  local y = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027
    + t * 1.061405429)))) * exp(-x * x)
  return neg and 2 - y or y
end

-- A blurred edge's share at `d` pixels outside it, for a blur of `sigma` pixels.
local function edge_share(d, sigma)
  return 0.5 * erfc(d / (sigma * sqrt(2)))
end

-- A ring a pixel wide round a box of composed pixels, as four fills.
function C.ring(layers, col, x, y, w, h, mode)
  layers[#layers + 1] = { fill = col, x = x, y = y, w = w, h = 1, mode = mode }
  layers[#layers + 1] = { fill = col, x = x, y = y + h - 1, w = w, h = 1, mode = mode }
  layers[#layers + 1] = { fill = col, x = x, y = y + 1, w = 1, h = h - 2, mode = mode }
  layers[#layers + 1] = { fill = col, x = x + w - 1, y = y + 1, w = 1, h = h - 2, mode = mode }
end

-- The mockups' glows and shadows (CSS drop-shadows and box-shadows) round a box of composed pixels,
-- as rings a pixel wide, each the glows' colour at the middle of its side: `glows` { color, a,
-- sigma } in composed pixels, the first under the next; `mask` the alpha of what casts them; the
-- rings from `from` out (1 by default). Four layers a ring: 3 sigma of reach, so a sigma of 10
-- composed pixels is 120 layers, near half of a picture's 256.
function C.glow_rings(layers, x, y, w, h, glows, mask, from)
  local reach = 0
  for _, gl in ipairs(glows) do
    reach = max(reach, ceil(3 * gl.sigma))
  end
  for d = reach, from or 1, -1 do
    local ca, cr, cg, cb = 0, 0, 0, 0
    for _, gl in ipairs(glows) do
      local a = gl.a * edge_share(d - 0.5, gl.sigma) * (mask or 1)
      local na = a + ca * (1 - a)
      if na > 0 then
        cr = (gl.color.r * a + cr * ca * (1 - a)) / na
        cg = (gl.color.g * a + cg * ca * (1 - a)) / na
        cb = (gl.color.b * a + cb * ca * (1 - a)) / na
      end
      ca = na
    end
    local al = r(ca * 255)
    if al > 0 then
      C.ring(layers, { r = r(cr), g = r(cg), b = r(cb), a = min(255, al) }, x - d, y - d, w + 2 * d,
        h + 2 * d)
    end
  end
end

-- The legends' balloon: the game's navy one (10297), its left side made from its right (the left
-- holds the tail) and its middle from the body's own (the mockups' p-navy), at the game's size,
-- 260 by 80, for a nine-slice of 14. Composed once, for every legend of the mod.
local navy = nil

function C.navy()
  if not navy then
    local layers = {
      { cg = 10297, src = { 40, 20, 200, 40 }, x = 14, y = 14, w = 232, h = 52 },
      { cg = 10297, src = { 24, 0, 232, 14 }, x = 14, y = 0 },
      { cg = 10297, src = { 24, 66, 232, 14 }, x = 14, y = 66 },
      { cg = 10297, src = { 256, 0, 14, 80 }, x = 246, y = 0 },
    }
    for j = 0, 13 do
      layers[#layers + 1] = { cg = 10297, src = { 269 - j, 0, 1, 80 }, x = j, y = 0 }
    end
    navy = image.compose("modern-ui:navy", layers, { w = 260, h = 80 })
  end
  return navy
end

local WHITE = { r = 255, g = 255, b = 255 }

-- The game's font is sized by its line, the mockups' by the em: the game's at 1.32 times the
-- mockup's size draws a line as wide and as tall (measured in the Lab: "Lia P. Leazas" at 27 is 114
-- by 15 composed pixels, as the mockup's 12.5 at the card's scale).
C.GAME_EM = 1.32

local Canvas = {}
Canvas.__index = Canvas

-- A picture whose top left is design (ox, oy), `k` composed pixels a design pixel.
function C.new(ox, oy, k)
  return setmetatable({ ox = ox, oy = oy, k = k, layers = {} }, Canvas)
end

-- A design box in the picture's pixels, its edges rounded so that neighbours meet.
function Canvas:box(x, y, w, h)
  local k = self.k
  local x0, y0 = r((x - self.ox) * k), r((y - self.oy) * k)
  return x0, y0, r((x + w - self.ox) * k) - x0, r((y + h - self.oy) * k) - y0
end

function Canvas:add(l)
  self.layers[#self.layers + 1] = l
end

-- A part of a CG (src {x, y, w, h}, nil for all of it) stretched into a design box.
function Canvas:part(cg, src, x, y, w, h, alpha)
  local lx, ly, lw, lh = self:box(x, y, w, h)
  if lw > 0 and lh > 0 then
    self:add({ cg = cg, src = src, x = lx, y = ly, w = lw, h = lh, alpha = alpha })
  end
end

-- A picture composed here already, at its own size.
function Canvas:pic(cg, x, y, alpha)
  self:add({ cg = cg, x = r((x - self.ox) * self.k), y = r((y - self.oy) * self.k), alpha = alpha })
end

function Canvas:fill(x, y, w, h, color)
  local lx, ly, lw, lh = self:box(x, y, w, h)
  if lw > 0 and lh > 0 then
    self:add({ fill = color, x = lx, y = ly, w = lw, h = lh })
  end
end

-- Text in the game's font; the style's sizes are design pixels. With `shadow`, a dark copy under
-- it, as the mockup's soft shadow under the outline (0 2px 3px). With `fit`, smaller until it fits
-- its box, where the mockup cut a long name off: down to `least` (design pixels; 75% of the size
-- without it), then, with `tight`, its letters closer down to that spacing, as the game's FitText2.
local fit_said = false

function Canvas:text(str, x, y, w, h, st, alpha)
  local k = self.k
  local lx, ly, lw, lh = self:box(x, y, w, h)
  local layer = {
    text = str, font = "game", face = st.face, size = r(st.size * k * C.GAME_EM), bold = st.bold,
    color = st.color or WHITE, align = st.align or "start", valign = st.valign or "center",
    outline = st.outline and { r = 0, g = 0, b = 0, w = max(1, r(st.outline * k)) } or nil,
    shadow = st.shadow and { x = 0, y = r(st.shadow * k), r = 0, g = 0, b = 0, a = st.shadow_a or 150 }
      or nil,
    spacing = st.spacing, x = lx, y = ly, w = lw, h = lh, alpha = alpha,
  }
  if st.fit and lw > 0 then
    local ok, tw = pcall(hud.text_width, str, layer)
    if not ok and not fit_said then
      fit_said = true
      rq.log("modern-ui: a text's width: " .. tostring(tw))
    end
    if ok and tw > lw then
      local least = min(layer.size, st.least and r(st.least * k * C.GAME_EM) or r(layer.size * 0.75))
      layer.size = max(least, floor(layer.size * lw / tw))
      ok, tw = pcall(hud.text_width, str, layer)
      while ok and tw > lw and layer.size > least do
        layer.size = layer.size - 1
        ok, tw = pcall(hud.text_width, str, layer)
      end
      if st.tight then
        local sp = st.spacing or 1
        while ok and tw > lw and sp > st.tight do
          sp = max(st.tight, sp - 0.25)
          layer.spacing = sp
          ok, tw = pcall(hud.text_width, str, layer)
        end
      end
    end
  end
  self:add(layer)
end

-- How wide a text draws in a style, in design pixels (nil when it cannot be measured): for what
-- follows it on its line.
function Canvas:text_width(str, st)
  local k = self.k
  local layer = {
    text = str, font = "game", face = st.face, size = r(st.size * k * C.GAME_EM), bold = st.bold,
    outline = st.outline and { r = 0, g = 0, b = 0, w = max(1, r(st.outline * k)) } or nil,
    spacing = st.spacing,
  }
  local ok, w = pcall(hud.text_width, str, layer)
  if ok and type(w) == "number" then
    return w / k
  end
  return nil
end

-- A nine-slice: `src` {x, y, w, h} in the CG, its borders `ins` {left, top, right, bottom} in CG
-- pixels, each CG pixel `s` design pixels; `center` false leaves the middle out, a table is the
-- middle's own part.
function Canvas:nine(cg, src, ins, x, y, w, h, s, center, alpha)
  local sx, sy, sw, sh = src[1], src[2], src[3], src[4]
  local l, t, rr, b = ins[1], ins[2], ins[3], ins[4]
  local dl, dt, dr, db = l * s, t * s, rr * s, b * s
  local mw, mh, cw, ch = w - dl - dr, h - dt - db, sw - l - rr, sh - t - b
  self:part(cg, { sx, sy, l, t }, x, y, dl, dt, alpha)
  self:part(cg, { sx + sw - rr, sy, rr, t }, x + w - dr, y, dr, dt, alpha)
  self:part(cg, { sx, sy + sh - b, l, b }, x, y + h - db, dl, db, alpha)
  self:part(cg, { sx + sw - rr, sy + sh - b, rr, b }, x + w - dr, y + h - db, dr, db, alpha)
  self:part(cg, { sx + l, sy, cw, t }, x + dl, y, mw, dt, alpha)
  self:part(cg, { sx + l, sy + sh - b, cw, b }, x + dl, y + h - db, mw, db, alpha)
  self:part(cg, { sx, sy + t, l, ch }, x, y + dt, dl, mh, alpha)
  self:part(cg, { sx + sw - rr, sy + t, rr, ch }, x + w - dr, y + dt, dr, mh, alpha)
  if center == nil or center == true then
    self:part(cg, { sx + l, sy + t, cw, ch }, x + dl, y + dt, mw, mh, alpha)
  elseif type(center) == "table" then
    self:part(cg, center, x + dl, y + dt, mw, mh, alpha)
  end
end

-- The party card's double gold line (10110) round a box, its marble in it: the card's hover panel,
-- the quest drawer and the PARTY tab. Each side is the card's own side whole, so its light runs as
-- the card's from the top corner to the bottom one: the left one's seven columns left of the
-- portrait slot (it was ten rows of the top left corner's ornament stretched down the side, a
-- thick line, and darker than the bottom left corner it met); the bottom left from the left lines
-- and the bottom's, as the card's own has the HP bar there.
-- With `split`, the box has a line across at that height (the quest drawer's handle): the marble
-- above it is the card's top rows, and under it the card's band right of the portrait, 212 wide
-- where the top is 172, row for row, so what is written there sits on the card's marble at 1.4
-- times its width and its own height (the whole marble stretched was 1.74 times both ways, soft).
-- `b` is the line's width, the card's 12 by default (the encounter bar's plate has 10, the card's
-- 12 pixels drawn in 10).
function Canvas:card_frame(x, y, w, h, split, b)
  b = b or 12
  local s = b / 12
  if split then
    self:part(10110, { 150, 12, 172, 66 }, x, y, w, split)
    self:part(10110, { 110, 78, 212, math.min(67, h - split) }, x, y + split, w, h - split)
  else
    local sh = math.min(124, 172 * h / w)
    self:part(10110, { 150, r(12 + (124 - sh) / 2), 172, r(sh) }, x, y, w, h)
  end
  self:part(10110, { 0, 0, 12, 12 }, x, y, b, b)
  self:part(10110, { 12, 0, 310, 12 }, x + b, y, w - 2 * b, b)
  self:part(10110, { 322, 0, 12, 12 }, x + w - b, y, b, b)
  self:part(10110, { 322, 12, 12, 146 }, x + w - b, y + b, b, h - 2 * b)
  self:part(10110, { 322, 158, 12, 12 }, x + w - b, y + h - b, b, b)
  self:part(10110, { 190, 158, 132, 12 }, x + b, y + h - b, w - 2 * b, b)
  self:part(10110, { 0, 158, 7, 12 }, x, y + h - b, 7 * s, b)
  self:part(10110, { 195, 158, 5, 12 }, x + 7 * s, y + h - b, 5 * s, b)
  self:part(10110, { 0, 12, 7, 146 }, x, y + b, 7 * s, h - 2 * b)
end

-- The card's own digits (10096, 9 by 10 each); any other character in the game's font.
local OTHER_W = { ["/"] = 5, ["%"] = 8, ["∞"] = 10 }
local DIGIT_TEXT = { size = 9, bold = true, outline = 0.6, align = "center" }

function C.digits_width(s, z)
  local w = 0
  for _, cp in utf8.codes(s) do
    if cp >= 48 and cp <= 57 then
      w = w + 9
    else
      w = w + (OTHER_W[utf8.char(cp)] or 7)
    end
  end
  return w * (z or 1)
end

function Canvas:digits(s, x, y, alpha, z)
  z = z or 1
  for _, cp in utf8.codes(s) do
    if cp >= 48 and cp <= 57 then
      self:part(10096, { (cp - 48) * 9, 0, 9, 10 }, x, y, 9 * z, 10 * z, alpha)
      x = x + 9 * z
    else
      local c = utf8.char(cp)
      local w = (OTHER_W[c] or 7) * z
      local st = DIGIT_TEXT
      if z ~= 1 then
        st = { size = 9 * z, bold = true, outline = 0.6, align = "center" }
      end
      self:text(c, x, y - 1 * z, w, 12 * z, st, alpha)
      x = x + w
    end
  end
end

-- The picture composed under `key`, `w` by `h` design pixels.
function Canvas:make(key, w, h)
  return image.compose(key, self.layers, { w = r(w * self.k), h = r(h * self.k) })
end

return C
