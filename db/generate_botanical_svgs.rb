#!/usr/bin/env ruby
# frozen_string_literal: true

OUT_DIR = File.expand_path('../public/images/seeds', __dir__)

def wrap_svg(title, subtitle, artwork)
  <<~SVG
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 600" width="600" height="600" role="img" aria-label="#{title}">
      <defs>
        <linearGradient id="linen" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#F6F2E9"/>
          <stop offset="100%" stop-color="#EAE3D4"/>
        </linearGradient>
        <linearGradient id="kraft" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="#DCC8AA"/>
          <stop offset="100%" stop-color="#CEB795"/>
        </linearGradient>
      </defs>
      <rect width="600" height="600" fill="url(#linen)"/>
      <rect x="28" y="28" width="544" height="544" fill="none" stroke="#1F3D2B" stroke-opacity="0.14" stroke-width="1.5"/>
      <circle cx="300" cy="275" r="165" fill="#EDE7DA" stroke="#1F3D2B" stroke-opacity="0.1" stroke-width="1"/>
      <!-- Minimalist kraft seed pouch silhouette -->
      <g transform="translate(365, 195) rotate(6)">
        <rect x="0" y="0" width="135" height="175" rx="6" fill="url(#kraft)" stroke="#9C8463" stroke-width="1.5"/>
        <line x1="0" y1="22" x2="135" y2="22" stroke="#9C8463" stroke-width="1" stroke-dasharray="4 3"/>
        <rect x="20" y="54" width="95" height="66" rx="2" fill="#F6F2E9" stroke="#1F3D2B" stroke-opacity="0.25" stroke-width="1"/>
        <circle cx="67.5" cy="80" r="10" fill="none" stroke="#1F3D2B" stroke-width="1.5"/>
        <path d="M67.5 90 V106 M67.5 96 C60 92 56 87 58 82 M67.5 98 C75 94 79 89 77 84" fill="none" stroke="#1F3D2B" stroke-width="1.4" stroke-linecap="round"/>
      </g>
      <!-- Botanical crop artwork -->
      #{artwork}
      <!-- Subtle botanical plate caption -->
      <text x="300" y="512" text-anchor="middle" font-family="Georgia, 'Times New Roman', serif" font-size="22" fill="#1F3D2B" letter-spacing="1.5">#{title.upcase}</text>
      <text x="300" y="538" text-anchor="middle" font-family="system-ui, -apple-system, sans-serif" font-size="12" fill="#5D6B60" letter-spacing="2.5">#{subtitle.upcase}</text>
    </svg>
  SVG
end

crops = {
  'ridge-gourd' => [
    'Ridge Gourd', 'Tori · Botanical Plate',
    <<~ART
      <g transform="translate(115, 130)">
        <path d="M90 30 C75 110 80 220 115 290 C128 310 148 304 152 282 C164 210 156 105 130 30 Z" fill="#467353" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M104 42 C96 125 100 220 124 285 M118 36 C115 120 118 220 135 288 M130 45 C135 125 138 215 145 278" fill="none" stroke="#1F3D2B" stroke-width="1.5" opacity="0.65"/>
        <path d="M110 30 C110 10 132 0 148 10" fill="none" stroke="#1F3D2B" stroke-width="3" stroke-linecap="round"/>
        <path d="M95 55 C55 30 30 60 55 88 C70 102 92 85 95 55 Z" fill="#6F9475" stroke="#1F3D2B" stroke-width="2"/>
        <ellipse cx="215" cy="305" rx="8" ry="12" fill="#2A342C"/>
        <ellipse cx="238" cy="316" rx="8" ry="12" fill="#2A342C" transform="rotate(24 238 316)"/>
        <ellipse cx="195" cy="322" rx="7" ry="11" fill="#2A342C" transform="rotate(-18 195 322)"/>
      </g>
    ART
  ],
  'summer-squash' => [
    'Summer Squash', 'Chappan Kaddu · Botanical Plate',
    <<~ART
      <g transform="translate(115, 145)">
        <path d="M135 90 C75 90 45 140 50 198 C55 250 95 278 140 278 C185 278 225 250 230 198 C235 140 205 90 135 90 Z" fill="#8FB38A" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M140 90 C120 135 120 235 140 278 M140 90 C168 135 168 235 140 278 M140 92 C92 135 90 235 130 276 M140 92 C192 135 192 235 150 276" fill="none" stroke="#1F3D2B" stroke-width="1.4" opacity="0.5"/>
        <path d="M130 92 L126 60 Q140 52 154 60 L150 92 Z" fill="#467353" stroke="#1F3D2B" stroke-width="2"/>
        <ellipse cx="240" cy="295" rx="9" ry="14" fill="#EFE4CC" stroke="#8C7352" stroke-width="1.5" transform="rotate(20 240 295)"/>
        <ellipse cx="265" cy="302" rx="9" ry="14" fill="#EFE4CC" stroke="#8C7352" stroke-width="1.5" transform="rotate(-15 265 302)"/>
      </g>
    ART
  ],
  'cabbage' => [
    'Cabbage', 'Patta Gobhi · Botanical Plate',
    <<~ART
      <g transform="translate(120, 140)">
        <path d="M55 215 C35 160 65 95 140 95 C215 95 245 160 225 215 C205 265 75 265 55 215 Z" fill="#9EC198" stroke="#1F3D2B" stroke-width="2.5"/>
        <circle cx="140" cy="175" r="76" fill="#B8D4B2" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M85 155 C115 110 175 110 202 165 C180 218 110 225 85 155 Z" fill="#CFE3CA" stroke="#1F3D2B" stroke-width="1.8"/>
        <path d="M105 165 C128 135 165 138 180 172" fill="none" stroke="#1F3D2B" stroke-width="1.6"/>
        <path d="M62 210 C80 248 130 262 140 250 M218 210 C200 248 150 262 140 250" fill="none" stroke="#1F3D2B" stroke-width="1.8"/>
        <circle cx="242" cy="285" r="5" fill="#2A342C"/>
        <circle cx="258" cy="293" r="5" fill="#2A342C"/>
        <circle cx="230" cy="298" r="5" fill="#2A342C"/>
      </g>
    ART
  ],
  'radish' => [
    'Radish', 'Mooli · Botanical Plate',
    <<~ART
      <g transform="translate(135, 100)">
        <path d="M110 135 C75 65 45 45 65 22 C85 5 110 45 118 130" fill="#5D8766" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M122 130 C135 45 170 8 186 28 C200 50 155 82 135 135" fill="#467353" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M118 130 C110 55 122 12 132 12 C145 12 140 60 128 132" fill="#739B7B" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M98 132 Q124 125 148 132 C152 195 142 290 124 355 C106 290 94 195 98 132 Z" fill="#FAF8F3" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M108 175 H125 M122 225 H138 M112 275 H126" stroke="#1F3D2B" stroke-opacity="0.35" stroke-width="1.5" stroke-linecap="round"/>
        <circle cx="205" cy="332" r="5.5" fill="#8C5942"/>
        <circle cx="222" cy="340" r="5.5" fill="#8C5942"/>
        <circle cx="192" cy="345" r="5.5" fill="#8C5942"/>
      </g>
    ART
  ],
  'carrot' => [
    'Carrot', 'Gajar · Botanical Plate',
    <<~ART
      <g transform="translate(130, 100)">
        <path d="M118 132 C95 75 65 52 80 28 M124 132 C122 68 118 22 132 16 M130 132 C158 75 186 48 176 24" fill="none" stroke="#3F6B4C" stroke-width="3" stroke-linecap="round"/>
        <path d="M72 48 L96 42 M115 38 L142 36 M162 46 L186 42" stroke="#5D8766" stroke-width="2.5" stroke-linecap="round"/>
        <path d="M95 134 Q124 126 152 134 L131 352 Q124 365 117 352 Z" fill="#D97441" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M105 180 H126 M124 230 H141 M112 280 H128" stroke="#8C3D18" stroke-opacity="0.45" stroke-width="1.8" stroke-linecap="round"/>
        <ellipse cx="205" cy="330" rx="5" ry="7" fill="#A68B67"/>
        <ellipse cx="220" cy="342" rx="5" ry="7" fill="#A68B67" transform="rotate(35 220 342)"/>
      </g>
    ART
  ],
  'coriander' => [
    'Coriander', 'Dhania · Botanical Plate',
    <<~ART
      <g transform="translate(120, 120)">
        <path d="M135 300 C135 230 120 170 95 105 M135 300 C140 220 158 160 185 95 M135 300 C136 210 136 140 138 75" fill="none" stroke="#1F3D2B" stroke-width="2.5" stroke-linecap="round"/>
        <path d="M95 105 C72 95 65 70 86 60 C98 72 108 82 95 105 Z" fill="#5D8766" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M138 75 C118 55 128 30 144 35 C158 45 154 65 138 75 Z" fill="#467353" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M185 95 C208 85 215 62 195 54 C180 65 174 82 185 95 Z" fill="#6F9475" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M115 175 C85 168 80 142 102 140 C118 145 122 162 115 175 Z" fill="#6F9475" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M155 170 C188 162 195 138 172 135 C156 140 150 158 155 170 Z" fill="#467353" stroke="#1F3D2B" stroke-width="2"/>
        <circle cx="215" cy="292" r="9" fill="#C9A875" stroke="#7A5D36" stroke-width="1.5"/>
        <circle cx="238" cy="302" r="9" fill="#C9A875" stroke="#7A5D36" stroke-width="1.5"/>
        <circle cx="196" cy="308" r="8.5" fill="#C9A875" stroke="#7A5D36" stroke-width="1.5"/>
      </g>
    ART
  ],
  'palak' => [
    'Palak (Spinach)', 'Palak · Botanical Plate',
    <<~ART
      <g transform="translate(120, 120)">
        <path d="M130 300 L130 220" stroke="#1F3D2B" stroke-width="3" stroke-linecap="round"/>
        <path d="M130 230 C75 210 62 130 112 75 C135 52 152 60 170 88 C205 142 185 215 130 230 Z" fill="#467353" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M130 228 L130 92 M130 175 L100 145 M130 155 L162 128 M130 130 L108 106" fill="none" stroke="#D9E6D6" stroke-width="1.6" stroke-linecap="round"/>
        <path d="M98 250 C60 235 45 182 72 148" fill="none" stroke="#1F3D2B" stroke-width="2" opacity="0.6"/>
        <circle cx="220" cy="295" r="7" fill="#BFA882" stroke="#736044" stroke-width="1.5"/>
        <circle cx="240" cy="304" r="7" fill="#BFA882" stroke="#736044" stroke-width="1.5"/>
      </g>
    ART
  ],
  'peas' => [
    'Peas (Matar)', 'Matar · Botanical Plate',
    <<~ART
      <g transform="translate(115, 130)">
        <path d="M70 110 C85 210 145 275 215 288 C222 250 185 160 112 95 C92 85 74 92 70 110 Z" fill="#5D8766" stroke="#1F3D2B" stroke-width="2.5"/>
        <circle cx="110" cy="130" r="16" fill="#8FB38A" stroke="#1F3D2B" stroke-width="2"/>
        <circle cx="136" cy="164" r="17" fill="#8FB38A" stroke="#1F3D2B" stroke-width="2"/>
        <circle cx="164" cy="198" r="17" fill="#8FB38A" stroke="#1F3D2B" stroke-width="2"/>
        <circle cx="190" cy="232" r="15" fill="#8FB38A" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M72 108 C55 75 72 45 96 52" fill="none" stroke="#1F3D2B" stroke-width="2.5" stroke-linecap="round"/>
        <circle cx="220" cy="312" r="10" fill="#779973" stroke="#1F3D2B" stroke-width="1.5"/>
        <circle cx="246" cy="316" r="10" fill="#779973" stroke="#1F3D2B" stroke-width="1.5"/>
      </g>
    ART
  ],
  'kasuri-methi' => [
    'Kasuri Methi', 'Methi · Botanical Plate',
    <<~ART
      <g transform="translate(120, 125)">
        <path d="M135 295 C135 210 132 150 135 85" fill="none" stroke="#1F3D2B" stroke-width="2.5" stroke-linecap="round"/>
        <ellipse cx="135" cy="70" rx="22" ry="26" fill="#5D8766" stroke="#1F3D2B" stroke-width="2"/>
        <ellipse cx="102" cy="96" rx="22" ry="18" transform="rotate(-32 102 96)" fill="#467353" stroke="#1F3D2B" stroke-width="2"/>
        <ellipse cx="168" cy="96" rx="22" ry="18" transform="rotate(32 168 96)" fill="#6F9475" stroke="#1F3D2B" stroke-width="2"/>
        <ellipse cx="98" cy="165" rx="24" ry="18" transform="rotate(-24 98 165)" fill="#6F9475" stroke="#1F3D2B" stroke-width="2"/>
        <ellipse cx="172" cy="165" rx="24" ry="18" transform="rotate(24 172 165)" fill="#467353" stroke="#1F3D2B" stroke-width="2"/>
        <rect x="210" y="295" width="12" height="10" rx="3" fill="#C49A45" stroke="#7A5A1A" stroke-width="1.2" transform="rotate(15 210 295)"/>
        <rect x="230" y="302" width="12" height="10" rx="3" fill="#C49A45" stroke="#7A5A1A" stroke-width="1.2" transform="rotate(-22 230 302)"/>
      </g>
    ART
  ],
  'beetroot' => [
    'Beetroot', 'Chukandar · Botanical Plate',
    <<~ART
      <g transform="translate(120, 105)">
        <path d="M126 142 C102 82 78 52 94 28 C110 15 126 65 130 140" fill="#467353" stroke="#8A2B45" stroke-width="2.2"/>
        <path d="M134 140 C145 65 170 22 186 38 C196 58 162 95 142 142" fill="#5D8766" stroke="#8A2B45" stroke-width="2.2"/>
        <path d="M84 195 C84 150 112 136 135 136 C158 136 186 150 186 195 C186 245 148 278 135 305 C122 278 84 245 84 195 Z" fill="#8A2B45" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M135 305 L135 338" stroke="#8A2B45" stroke-width="2.5" stroke-linecap="round"/>
        <circle cx="215" cy="312" r="7" fill="#9E7E5B" stroke="#5E4932" stroke-width="1.5"/>
        <circle cx="234" cy="322" r="7" fill="#9E7E5B" stroke="#5E4932" stroke-width="1.5"/>
      </g>
    ART
  ],
  'turnip' => [
    'Turnip', 'Shalgam · Botanical Plate',
    <<~ART
      <g transform="translate(120, 105)">
        <path d="M128 142 C105 85 82 55 96 28 C114 20 128 65 132 140" fill="#5D8766" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M136 140 C150 65 175 24 188 40 C196 62 162 95 142 142" fill="#467353" stroke="#1F3D2B" stroke-width="2"/>
        <path d="M80 198 C80 155 110 138 135 138 C160 138 190 155 190 198 C190 245 152 275 135 298 C118 275 80 245 80 198 Z" fill="#F7F3EA" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M83 188 C86 154 112 138 135 138 C158 138 184 154 187 188 Q135 198 83 188 Z" fill="#9D6B8C" opacity="0.85"/>
        <path d="M135 298 L135 334" stroke="#1F3D2B" stroke-width="2" stroke-linecap="round"/>
        <circle cx="220" cy="318" r="5" fill="#2A342C"/>
        <circle cx="236" cy="326" r="5" fill="#2A342C"/>
      </g>
    ART
  ],
  'tomato' => [
    'Tomato', 'Tamatar · Botanical Plate',
    <<~ART
      <g transform="translate(120, 125)">
        <path d="M138 80 L138 118" stroke="#1F3D2B" stroke-width="3" stroke-linecap="round"/>
        <circle cx="138" cy="195" r="78" fill="#C94B38" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M138 122 L116 105 L132 126 L104 132 L134 134 L138 156 L144 134 L172 130 L146 125 L162 105 Z" fill="#3F6B4C" stroke="#1F3D2B" stroke-width="1.6"/>
        <path d="M98 168 C94 182 96 202 104 214" fill="none" stroke="#F4D3C8" stroke-width="3" stroke-linecap="round" opacity="0.7"/>
        <ellipse cx="235" cy="285" rx="6" ry="8" fill="#EFE0BE" stroke="#9C8459" stroke-width="1.3" transform="rotate(20 235 285)"/>
        <ellipse cx="252" cy="296" rx="6" ry="8" fill="#EFE0BE" stroke="#9C8459" stroke-width="1.3" transform="rotate(-18 252 296)"/>
      </g>
    ART
  ],
  'chilli' => [
    'Chilli (Mirch)', 'Mirch · Botanical Plate',
    <<~ART
      <g transform="translate(125, 115)">
        <path d="M140 85 C140 60 154 45 168 48" fill="none" stroke="#1F3D2B" stroke-width="3" stroke-linecap="round"/>
        <path d="M124 88 Q140 80 156 88 C162 155 148 235 102 308 C92 260 112 160 124 88 Z" fill="#467353" stroke="#1F3D2B" stroke-width="2.5"/>
        <path d="M162 110 Q176 104 188 112 C192 170 176 240 135 298 C134 252 150 172 162 110 Z" fill="#C44335" stroke="#1F3D2B" stroke-width="2.5"/>
        <circle cx="222" cy="306" r="5" fill="#EBD7A7" stroke="#9C8459" stroke-width="1.2"/>
        <circle cx="238" cy="314" r="5" fill="#EBD7A7" stroke="#9C8459" stroke-width="1.2"/>
      </g>
    ART
  ]
}

crops.each do |slug, (title, subtitle, art)|
  File.write(File.join(OUT_DIR, "#{slug}.svg"), wrap_svg(title, subtitle, art))
end

puts "Generated #{crops.size} botanical SVG plates in #{OUT_DIR}"
