# Turing demos

Six interactive programs for the desktop Turing compiler.

On Windows x64, extract `turing-demos-v0.1.0-windows-x86_64.zip` to a writable folder. Keep each executable with its assets. No compiler installation needed.

From source, use **turing-rs v0.1.0**, not OpenTuring. Run `turing run main.t --jit` in a demo folder. To run a check, substitute its filename, e.g. `turing run check.t --jit --headless`.

## Fluid

<img src="previews/fluid.webp" alt="A stroke pulls blue and gold ink into vortices" width="720">

Drag to paint, right-drag to swirl. Space pauses, period steps. The solver runs on the GPU using `fluid.wgsl` and requires DirectX 12, Vulkan or Metal.

## Wave function collapse

<img src="previews/city.webp" alt="A coastal town takes shape, followed by its observatory, music hall and florist" width="720">

Press S and enter `4` to visit all twelve interiors. Space rebuilds or pauses, N steps, F finishes and R picks a new seed. Clicking a plot changes the order of collapse, not the final town. Click a building to enter.

## Soft bodies

<img src="previews/softbody.webp" alt="A beach ball collides with a hanging sheet and the cloth springs back" width="720">

Drag the cloth or a ball. Right-drag to cut the fabric or puncture a ball. G reverses gravity, R resets.

## Triangles

<img src="previews/triangles.webp" alt="Translucent triangles reconstruct a puffin, then a slider reveals the photograph" width="720">

Each triangle reduces the RGB error across the fitted canvas. Press O to open a JPG or PNG in the run folder. Drag to compare, S exports PNG and V exports SVG. K saves progress. Reopen the same image and press L to resume.

## MNIST

<img src="previews/mnist.webp" alt="The decoder moves between a handwritten seven and one on the digit map" width="720">

Hover to generate a digit. Click a sample to inspect it, or press 7 then 1 to interpolate between the two. The map and classifier are separate models. The `mnist` folder includes their training code and data credits.

## Handwriting

<img src="previews/handwriting.webp" alt="The pen writes Hello Turing in connected cursive strokes" width="720">

Press W in MNIST or run `words.t`. Type a phrase, click the paper to replay it, or press Enter for another take. Ctrl+S saves the sheet without the controls.
