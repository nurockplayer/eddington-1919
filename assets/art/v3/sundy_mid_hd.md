# Sundy HD camp and clearing

OpenAI ImageGen (built-in), 2026-12-01 JST.

Reference: [`sundy_panorama.png`](https://github.com/nurockplayer/eddington-1919/blob/311723818f7edda51bb515b33c1fc7b2160c7e21/assets/art/v3/sundy_panorama.png) at 1500 px wide for inpainting, with [`sundy_mid.png`](https://github.com/nurockplayer/eddington-1919/blob/311723818f7edda51bb515b33c1fc7b2160c7e21/assets/art/v3/sundy_mid.png) supplying the original camp silhouette.

## Prompt

> Edit this exact panoramic Roça Sundy copperplate print as a foreground-foliage removal inpaint. Erase the large foreground palm trunks, fronds and banana leaves at extreme left and right and the foliage filling the bottom corners. Restore the open sandy camp clearing beneath them, continuation of fine puddle and sparse grass hatching, through both bottom corners right to the edges. Keep the sea/hill line, distant trees, distant house and all the central camp elements in their exact positions. Nothing in the flat ivory sky. Keep the original very wide 2.22:1 framing and the same horizon height, composition and perspective. Match the black-brown ink, directional hatch pitch and paper closely. Fine individually readable engraved lines, no wash, haze, blur, text, frame or scenery additions.

## Post-processing

Removed the side foliage in the generated plate. Registered the edit to the original panorama, shifted it up one native pixel and matched its paper color. Ran [FSRCNN ×2 weights](https://github.com/Saafke/FSRCNN_Tensorflow/blob/master/models/FSRCNN_x2.pb), run locally through OpenCV `dnn_superres` 4.14.0. Retained the super-resolved original shelter and clearing, recovered instrument edges from the source, then extended the clearing beneath the old foreground mask using the revealed plate. Exported registered 3738 × 1684 RGBA.
