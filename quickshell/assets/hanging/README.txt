Upside-down pixel Spider-Man, transparent background (19 x 29 sprite pixels).

spidey_hanging_1x.png  native 19x29  (source of truth; scale by whole numbers only)
spidey_hanging_4x.png  76x116
spidey_hanging_8x.png  152x232

Display with smooth: false, mipmap: false. Use an integer scale per sprite pixel (e.g. 5px -> 95x145).

The white strip that was baked into the top (the thread gap between the legs) is now transparent.
The app draws the thread instead, so it matches the web's thread thickness.
Thread attach point, in sprite pixels from the sprite's top-left: x = 9.5, y = 8.5
(multiply by the px-per-sprite-pixel scale). The thread runs straight down the gap and ends there.
Colors (unchanged from the original): red #FF0000, blue #3A65C2, outline #000000, eyes #FFFFFF.
