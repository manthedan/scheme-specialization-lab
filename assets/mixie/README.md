# Mixie in the Loop

[![Mixie sticking his tongue out against a floating Lisp interpreter](preview.jpg)](../mixie-in-the-loop.mp4)

[Full film · 1080p60](../mixie-in-the-loop.mp4) · [Smaller copy · 720p30](../mixie-share.mp4) · [Interactive viewer](play.html) · [Animated GLB](../mixie.glb) · [Blender rig](../mixie-rig.blend) · [Transparent portrait](../mixie-holographic.png)

Mixie is a Lisp shoggoth named after [`mix`](../../mix.scm). He carries a
smiley with one tentacle and waves a λ flag with another. The [original
art](../lisp-shoggoth.png) is still the lab logo. The [portrait
prompt](portrait-prompt.md) describes the separate collectible-style
illustration.

The animation uses a sculpted mesh and 74 bones. Five hinged eyelids move
over spherical eyes. Each pupil shares a circular seam with the white of
its eye. Seven tentacle chains bend independently. The raised λ follows
the same ten bones as the pennant. About a second into each ten-second
loop, Mixie sticks out his tongue, flicks it sideways and blinks. Three
bones control the slide, bend and flick in [the rig](rig.py).

The source drifting behind Mixie is
[the lab’s self-interpreter](../../lisp/self.scm), a Lisp program written
in the language it evaluates.

## Play and edit

Download [play.html](play.html) and open it in a browser. Drag to turn
Mixie around or press **Play loop** to see him in motion. The viewer
includes its own copy of the animated model.

Open the Blender file and press Space. The action runs at 60 fps from
frame 0 through 599. The matching pose at 600 closes the loop. Toggle
viewport overlays to see the bones. The GLB contains the mesh, skin,
materials and one animation named **In the loop**.

The movie uses a [custom shader](foil.frag) inspired by the foil and
glitter in [Holospot](https://github.com/dmitrykurash/holospot). It samples
the light and viewing directions against grooves on the surface, with
small variations in flake orientation. The GLB carries standard glTF
clearcoat and iridescence. The custom lighting, glitter and code backdrop
are part of the film renderer. Other viewers will vary in appearance.

## Rebuild the model

[Sculpt](sculpt.py) shapes the body around the [tentacle paths](limbs.py).
[Surface](surface.py) adds the face and props and bakes ambient occlusion.
[Rig](rig.py) attaches the bones and animates them. From the project root,
run the three steps in order.

```sh
for step in sculpt surface rig; do
  uv run --no-project --with numpy --with scipy --with scikit-image \
    --with fast-simplification --with trimesh --with embreex \
    python -B "assets/mixie/$step.py" || break
done
```

The new model lands in `out/mixie/model/mixie.glb`. Preview it in Blender
and copy it to `assets/mixie.glb` when you want to render your changes.

## Render the film again

The [renderer](render.py) reads the animation from the included GLB using
[a small loader](motion.py) specific to this mesh and its sampled motion.
It renders at twice the output dimensions, then downsamples and adds
bloom. It requires desktop OpenGL 3.3 with EGL, FFmpeg with libx264,
and DejaVu Sans Mono at the Linux path in `typeset`. From the project
root, use a separate environment with the following packages.

```sh
uv run --no-project --with numpy --with scipy --with moderngl --with freetype-py python -B assets/mixie/render.py test
uv run --no-project --with numpy --with scipy --with moderngl --with freetype-py python -B assets/mixie/render.py
```

The first command draws sample frames. The second writes the silent
1920 × 1080 H.264 loop to `out/mixie/mixie-in-the-loop.mp4`. The checked-in
film stays untouched.
