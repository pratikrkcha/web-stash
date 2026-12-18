WEB STASH ASSETS (all PNG, transparent background)

webs/   hand-drawn spider webs, cut from the reference image
  *_white.png  light lines (#ECF2FF) -> use on the dark glass card
  *_ink.png    near-black lines      -> use only on light backgrounds
  web_full             full orb web
  web_corner_top_left  anchor point at top-left   (use in the card's top-left corner)
  web_corner_right     anchor point on right edge
  web_corner_bottom_left / web_corner_bottom_right
  Mirror horizontally/vertically in QML (mirror: true / transform scale -1) for other corners.
  Native size is ~800-1200px: always scale down, never up.

sprite/ pixel Spider-Man, 17x25 grid, grid lines and watermark removed
  spidey_1x.png   native 17x25   (smoothing MUST be off)
  spidey_8x.png   136x200
  spidey_16x.png  272x400
  In QML: Image { smooth: false; mipmap: false; fillMode: Image.PreserveAspectFit }
  Colors: red #CD3531, blue #364EFD, outline #0A0A0E, eyes #FFFFFF
