# Turing demos

[Windows x64](https://github.com/iris8721/turing-demos/releases/download/v0.1.0/turing-demos-v0.1.0-windows-x86_64.zip) — extract the whole ZIP and run any demo.

From source, run `turing run main.t --jit` in a demo folder with [Turing v0.1.0](https://github.com/iris8721/turing/releases/tag/v0.1.0), not OpenTuring.

## Fluid

<img src="previews/fluid.webp" alt="A stroke pulls blue and gold ink into vortices" width="720">

Drag to paint, right-drag to swirl. The WGSL solver requires DirectX 12, Vulkan or Metal.

## Wave function collapse

<img src="previews/city.webp" alt="A coastal town takes shape, followed by its observatory, music hall and florist" width="720">

Space rebuilds the town. Click a building to enter. Press S and enter `4` for all twelve interiors.

## Soft bodies

<img src="previews/softbody.webp" alt="A beach ball collides with a hanging sheet and the cloth springs back" width="720">

Drag to pull, right-drag to cut. G reverses gravity.

## Triangles

<img src="previews/triangles.webp" alt="Translucent triangles reconstruct a puffin, then a slider reveals the photograph" width="720">

O opens a photo. Drag to compare. S exports PNG, V exports SVG. K saves progress, L resumes.

## MNIST

<img src="previews/mnist.webp" alt="The decoder moves between a handwritten seven and one on the digit map" width="720">

Hover to generate a digit, click to inspect a sample, or press 7 then 1 to interpolate.

## Handwriting

<img src="previews/handwriting.webp" alt="The pen writes Hello Turing in connected cursive strokes" width="720">

Press W in MNIST or run `words.t`. Enter rewrites the phrase. Ctrl+S saves the page.
