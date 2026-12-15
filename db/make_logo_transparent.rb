#!/usr/bin/env ruby
# frozen_string_literal: true

require 'zlib'

SRC = '/Users/viveknehra/.gemini/antigravity/brain/a2898b74-b22e-459c-9e34-03b3842b0dea/.user_uploaded/media_1797339940586_9a8563d9.png'
OUT1 = File.expand_path('../public/images/urbane-logo.png', __dir__)
OUT2 = File.expand_path('../shopify-theme/assets/urbane-logo.png', __dir__)

def paeth(a, b, c)
  p = a + b - c
  pa = (p - a).abs
  pb = (p - b).abs
  pc = (p - c).abs
  return a if pa <= pb && pa <= pc
  return b if pb <= pc
  c
end

def read_rgba_png(path)
  raw = File.binread(path)
  raise 'Not a PNG' unless raw[0, 8] == "\x89PNG\r\n\x1A\n".b

  pos = 8
  w = h = 0
  idat = +''.b
  while pos < raw.bytesize
    len = raw[pos, 4].unpack1('N')
    type = raw[pos + 4, 4]
    chunk = raw[pos + 8, len]
    pos += 12 + len
    case type
    when 'IHDR'
      w, h, depth, ctype, _comp, _filt, interlace = chunk.unpack('NNCCCCC')
      raise "Unsupported PNG format: depth=#{depth} ctype=#{ctype} interlace=#{interlace}" unless depth == 8 && ctype == 6 && interlace == 0
    when 'IDAT'
      idat << chunk
    when 'IEND'
      break
    end
  end

  inflated = Zlib::Inflate.inflate(idat).bytes
  bpp = 4
  stride = w * bpp
  pixels = Array.new(h) { Array.new(stride, 0) }

  idx = 0
  h.times do |y|
    ftype = inflated[idx]
    idx += 1
    row = pixels[y]
    prev = y > 0 ? pixels[y - 1] : Array.new(stride, 0)
    stride.times do |x|
      val = inflated[idx]
      idx += 1
      a = x >= bpp ? row[x - bpp] : 0
      b = prev[x]
      c = x >= bpp ? prev[x - bpp] : 0
      row[x] = case ftype
               when 0 then val
               when 1 then (val + a) & 0xFF
               when 2 then (val + b) & 0xFF
               when 3 then (val + ((a + b) >> 1)) & 0xFF
               when 4 then (val + paeth(a, b, c)) & 0xFF
               else raise "Unknown filter #{ftype}"
               end
    end
  end

  [w, h, pixels]
end

def png_chunk(type, data)
  body = type.b + data.b
  crc = Zlib.crc32(body)
  [data.bytesize].pack('N') + body + [crc].pack('N')
end

def write_rgba_png(path, w, h, pixels)
  raw_scanlines = +''.b
  pixels.each do |row|
    raw_scanlines << "\x00".b
    raw_scanlines << row.pack('C*')
  end

  ihdr = [w, h, 8, 6, 0, 0, 0].pack('NNCCCCC')
  idat = Zlib::Deflate.deflate(raw_scanlines, Zlib::BEST_COMPRESSION)

  out = "\x89PNG\r\n\x1A\n".b +
        png_chunk('IHDR', ihdr) +
        png_chunk('IDAT', idat) +
        png_chunk('IEND', '')
  File.binwrite(path, out)
end

w, h, pixels = read_rgba_png(SRC)
# Sample background color from top-left pixel
bg_r, bg_g, bg_b = pixels[2][8], pixels[2][9], pixels[2][10]
puts "Sampled background RGB: (#{bg_r}, #{bg_g}, #{bg_b})"

min_x = w
max_x = 0
min_y = h
max_y = 0

h.times do |y|
  row = pixels[y]
  w.times do |x|
    i = x * 4
    r = row[i]
    g = row[i + 1]
    b = row[i + 2]
    a = row[i + 3]
    next if a == 0

    dr = r - bg_r
    dg = g - bg_g
    db = b - bg_b
    dist = Math.sqrt(dr * dr + dg * dg + db * db)

    if dist <= 22.0
      row[i + 3] = 0
    elsif dist < 64.0
      t = (dist - 22.0) / 42.0
      new_a = (t * 255.0).round.clamp(0, 255)
      # Decontaminate edge color away from beige background
      if t > 0.05
        row[i]     = ((r - bg_r * (1.0 - t)) / t).round.clamp(0, 255)
        row[i + 1] = ((g - bg_g * (1.0 - t)) / t).round.clamp(0, 255)
        row[i + 2] = ((b - bg_b * (1.0 - t)) / t).round.clamp(0, 255)
      end
      row[i + 3] = [a, new_a].min
    end

    if row[i + 3] > 8
      min_x = x if x < min_x
      max_x = x if x > max_x
      min_y = y if y < min_y
      max_y = y if y > max_y
    end
  end
end

# Tight crop with 8px transparent padding for crisp sizing in header
pad = 8
cx0 = [min_x - pad, 0].max
cy0 = [min_y - pad, 0].max
cx1 = [max_x + pad, w - 1].min
cy1 = [max_y + pad, h - 1].min
cw = cx1 - cx0 + 1
ch = cy1 - cy0 + 1

cropped = (cy0..cy1).map { |y| pixels[y][(cx0 * 4)..(cx1 * 4 + 3)] }
write_rgba_png(OUT1, cw, ch, cropped)
write_rgba_png(OUT2, cw, ch, cropped)
puts "Wrote transparent cropped logo (#{cw}x#{ch}) to #{OUT1} and #{OUT2}"
