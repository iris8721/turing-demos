@group(0) @binding(0) var<uniform> params: array<vec4f, 4>;
@group(0) @binding(1) var linearSampler: sampler;
@group(0) @binding(2) var a: texture_2d<f32>;
@group(0) @binding(3) var b: texture_2d<f32>;
@group(0) @binding(4) var c: texture_2d<f32>;
@group(0) @binding(5) var d: texture_2d<f32>;

const X = vec2i(1, 0);
const Y = vec2i(0, 1);
const halfX = vec2f(0.5, 0.0);
const halfY = vec2f(0.0, 0.5);
const speedLimit = 640.0;

fn sampleAt(image: texture_2d<f32>, uv: vec2f) -> vec4f {
    return textureSampleLevel(image, linearSampler, uv, 0.0);
}

fn scalar(value: f32) -> vec4f {
    return vec4f(value, 0.0, 0.0, 1.0);
}

fn blocked(mask: texture_2d<f32>, p: vec2i, size: vec2i) -> bool {
    if any(p < vec2i(0)) || any(p >= size) {
        return true;
    }
    return textureDimensions(mask).x > 1u && textureLoad(mask, p, 0).r > 0.5;
}

// Each fluid cell owns its right and bottom faces, in grid cells per second.
fn faces(v: vec2f, mask: texture_2d<f32>, p: vec2i, size: vec2i) -> vec4f {
    let closed = vec2<bool>(blocked(mask, p + X, size), blocked(mask, p + Y, size));
    let bounded = clamp(v, vec2f(-speedLimit), vec2f(speedLimit));
    return vec4f(select(bounded, vec2f(0.0), closed), 0.0, 1.0);
}

fn brushOffset(pos: vec2f, size: vec2f) -> vec2f {
    let scale = size / max(params[1].x * size.y, 0.5);
    let axis = (params[0].zw - params[0].xy) * scale;
    let delta = (pos - params[0].xy) * scale;
    let t = saturate(dot(delta, axis) / max(dot(axis, axis), 1e-8));
    return delta - t * axis;
}

@fragment
fn wall(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2f(textureDimensions(a));
    let delta = brushOffset(uv, size);
    let old = textureLoad(a, vec2i(uv * size), 0).r;
    return scalar(select(old, params[1].y, dot(delta, delta) <= 1.0));
}

@fragment
fn cut(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2f(textureDimensions(a));
    let distance = length(brushOffset(uv, size));
    let feather = 1.0 / max(params[1].x * size.y, 1.0);
    let keep = smoothstep(1.0, 1.0 + feather, distance);
    return textureLoad(a, vec2i(uv * size), 0) * keep;
}

@fragment
fn splat(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2f(textureDimensions(a));
    let p = vec2i(uv * size);
    let maskSize = vec2i(textureDimensions(b));
    if blocked(b, vec2i(uv * vec2f(maskSize)), maskSize) {
        return vec4f(0.0);
    }
    let old = textureLoad(a, p, 0).rgb;
    if params[1].y > 0.5 {
        let dx = brushOffset(uv + halfX / size, size);
        let dy = brushOffset(uv + halfY / size, size);
        let weight = exp(-vec2f(dot(dx, dx), dot(dy, dy)));
        // sqrt(2e) normalizes the peak of r * exp(-r*r).
        let turn = 2.331644 * params[2].y * vec2f(-dx.y, dy.x);
        return faces(old.xy + weight * (params[1].zw + turn), b, p, vec2i(size));
    }
    let delta = brushOffset(uv, size);
    let ink = vec3f(params[1].zw, params[2].x) * exp(-dot(delta, delta));
    return vec4f(clamp(old + ink, vec3f(0.0), vec3f(8.0)), 1.0);
}

// Circulation lives at the corner shared by four fluid cells.
@fragment
fn curl(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2i(textureDimensions(a));
    let p = vec2i(uv * vec2f(size));
    if blocked(b, p, size) || blocked(b, p + X, size) ||
       blocked(b, p + Y, size) || blocked(b, p + X + Y, size) {
        return scalar(0.0);
    }
    let v = textureLoad(a, p, 0).xy;
    let dv = textureLoad(a, p + X, 0).y - v.y;
    let du = textureLoad(a, p + Y, 0).x - v.x;
    return scalar(dv - du);
}

fn rotation(p: vec2i, size: vec2i) -> f32 {
    if any(p < vec2i(0)) || any(p >= size) {
        return 0.0;
    }
    return textureLoad(b, p, 0).r;
}

fn cornerForce(p: vec2i, size: vec2i) -> vec2f {
    let omega = rotation(p, size);
    let gx = abs(rotation(p + X, size)) - abs(rotation(p - X, size));
    let gy = abs(rotation(p + Y, size)) - abs(rotation(p - Y, size));
    let tangent = vec2f(gy, -gx);
    let direction = tangent * inverseSqrt(dot(tangent, tangent) + 0.01 * omega * omega + 0.25);
    let angle = omega * params[0].x;
    return direction * angle * inverseSqrt(1.0 + angle * angle);
}

@fragment
fn confine(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2i(textureDimensions(a));
    let p = vec2i(uv * vec2f(size));
    if blocked(c, p, size) {
        return vec4f(0.0);
    }
    let opposite = vec2f(cornerForce(p - Y, size).x, cornerForce(p - X, size).y);
    let impulse = 0.5 * params[0].y * (cornerForce(p, size) + opposite);
    return faces(textureLoad(a, p, 0).xy + impulse, c, p, size);
}

@fragment
fn divergence(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2i(textureDimensions(a));
    let p = vec2i(uv * vec2f(size));
    if blocked(b, p, size) {
        return scalar(0.0);
    }
    let outflow = textureLoad(a, p, 0).xy;
    var net = outflow.x + outflow.y;
    if p.x > 0 { net -= textureLoad(a, p - X, 0).x; }
    if p.y > 0 { net -= textureLoad(a, p - Y, 0).y; }
    return scalar(net);
}

@fragment
fn decay(@location(0) uv: vec2f) -> @location(0) vec4f {
    let p = vec2i(uv * vec2f(textureDimensions(a)));
    return scalar(textureLoad(a, p, 0).r * params[0].x);
}

fn neighbor(p: vec2i, size: vec2i, center: f32) -> f32 {
    if blocked(c, p, size) { return center; }
    return textureLoad(a, p, 0).r;
}

@fragment
fn pressure(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2i(textureDimensions(a));
    let p = vec2i(uv * vec2f(size));
    if blocked(c, p, size) {
        return scalar(0.0);
    }
    let center = textureLoad(a, p, 0).r;
    let horizontal = neighbor(p - X, size, center) + neighbor(p + X, size, center);
    let vertical = neighbor(p - Y, size, center) + neighbor(p + Y, size, center);
    let next = 0.25 * (horizontal + vertical - textureLoad(b, p, 0).r);
    let old = textureLoad(d, p, 0).r;
    return scalar(center + 1.30 * (next - center) + params[0].x * (center - old));
}

@fragment
fn project(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2i(textureDimensions(a));
    let p = vec2i(uv * vec2f(size));
    if blocked(c, p, size) {
        return vec4f(0.0);
    }
    let center = textureLoad(a, p, 0).r;
    let right = neighbor(p + X, size, center);
    let down = neighbor(p + Y, size, center);
    let gradient = vec2f(right, down) - vec2f(center);
    return faces(textureLoad(b, p, 0).xy - gradient, c, p, size);
}

fn velocity(pos: vec2f, stepUV: vec2f) -> vec2f {
    let vx = sampleAt(a, (pos - halfX) * stepUV).x;
    let vy = sampleAt(a, (pos - halfY) * stepUV).y;
    // The left and top boundary faces are implicit zeros, not clamped texels.
    return vec2f(vx, vy) * saturate(pos);
}

fn clipTrace(origin: vec2f, end: vec2f) -> vec2f {
    var cell = vec2i(origin);
    let last = vec2i(end);
    if textureDimensions(c).x == 1u || all(cell == last) {
        return end;
    }
    let travel = end - origin;
    let dir = select(vec2i(-1), vec2i(1), travel >= vec2f(0.0));
    let edge = vec2f(cell + max(dir, vec2i(0)));
    let stride = vec2f(1.0) / max(abs(travel), vec2f(1e-7));
    var crossing = abs(edge - origin) * stride;
    // Testing only the endpoints lets fast strokes cross thin walls.
    while any(cell != last) {
        let crossX = cell.y == last.y || (cell.x != last.x && crossing.x <= crossing.y);
        let t = select(crossing.y, crossing.x, crossX);
        if crossX {
            cell.x += dir.x;
            crossing.x += stride.x;
        } else {
            cell.y += dir.y;
            crossing.y += stride.y;
        }
        if textureLoad(c, cell, 0).r > 0.5 {
            return origin + travel * max(t - 0.001, 0.0);
        }
    }
    return end;
}

fn trace(pos: vec2f, size: vec2f, stepUV: vec2f, dt: f32) -> vec2f {
    let k1 = dt * velocity(pos, stepUV);
    let k2 = dt * velocity(pos - 0.5 * k1, stepUV);
    let k3 = dt * velocity(pos - 0.75 * k2, stepUV);
    let delta = (2.0 * k1 + 3.0 * k2 + 4.0 * k3) / 9.0;
    let end = clamp(pos - delta, vec2f(0.0001), size - vec2f(0.0001));
    return clipTrace(pos, end);
}

@fragment
fn advect(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2f(textureDimensions(a));
    let stepUV = vec2f(1.0) / size;
    let pos = uv * size;
    let p = vec2i(pos);
    if blocked(c, p, vec2i(size)) {
        return vec4f(0.0);
    }
    let dt = clamp(params[0].x, 0.0, 1.0 / 60.0);
    let retention = exp(-dt * params[0].y);
    if params[0].z > 0.5 {
        let center = vec2f(p) + vec2f(0.5);
        let px = trace(center + halfX, size, stepUV, dt);
        let py = trace(center + halfY, size, stepUV, dt);
        let vx = sampleAt(b, (px - halfX) * stepUV).x * saturate(px.x);
        let vy = sampleAt(b, (py - halfY) * stepUV).y * saturate(py.y);
        return faces(retention * vec2f(vx, vy), c, p, vec2i(size));
    }
    let origin = trace(pos, size, stepUV, dt);
    return vec4f(sampleAt(b, origin * stepUV).rgb * retention, 1.0);
}

fn peak(rgb: vec3f) -> f32 {
    return max(max(rgb.r, rgb.g), rgb.b);
}

fn diagonalMean(image: texture_2d<f32>, uv: vec2f, radius: vec2f) -> vec3f {
    let other = vec2f(radius.x, -radius.y);
    let first = sampleAt(image, uv + radius).rgb + sampleAt(image, uv - radius).rgb;
    let second = sampleAt(image, uv + other).rgb + sampleAt(image, uv - other).rgb;
    return (first + second) * 0.25;
}

@fragment
fn bloomDown(@location(0) uv: vec2f) -> @location(0) vec4f {
    let texel = vec2f(1.0) / vec2f(textureDimensions(a));
    if params[0].x > 0.5 {
        let ink = diagonalMean(a, uv, texel * 0.86);
        let strength = peak(ink);
        let knee = smoothstep(0.08, 0.60, strength);
        return vec4f(ink * (knee / (1.0 + 0.65 * strength)), 1.0);
    }
    let inner = diagonalMean(a, uv, 0.5 * texel);
    let outer = diagonalMean(a, uv, 1.5 * texel);
    return vec4f(mix(inner, outer, 0.25), 1.0);
}

@fragment
fn bloomUp(@location(0) uv: vec2f) -> @location(0) vec4f {
    let broad = diagonalMean(a, uv, vec2f(0.67) / vec2f(textureDimensions(a)));
    let local = diagonalMean(b, uv, vec2f(0.95) / vec2f(textureDimensions(b)));
    return vec4f(mix(broad, local, 0.22), 1.0);
}

@fragment
fn sunrays(@location(0) uv: vec2f) -> @location(0) vec4f {
    let stride = (vec2f(0.5) - uv) * (0.32 / 20.0);
    var light = vec4f(0.0);
    var weight = 1.0;
    var total = 0.0;
    for (var i = 0; i < 20; i++) {
        let ink = sampleAt(a, uv + f32(i) * stride).rgb;
        let density = peak(ink);
        let scattered = ink / (0.42 + density);
        let shadow = density / (0.075 + density);
        light += weight * vec4f(scattered, shadow);
        total += weight;
        weight *= 0.946;
    }
    return light / total;
}

@fragment
fn blur(@location(0) uv: vec2f) -> @location(0) vec4f {
    let stepUV = 1.4 * params[0].xy / vec2f(textureDimensions(a));
    let pair = sampleAt(a, uv - stepUV) + sampleAt(a, uv + stepUV);
    return sampleAt(a, uv) * 0.375 + pair * 0.3125;
}

fn litInk(uv: vec2f, ink: vec3f, exposure: f32, shading: f32) -> vec3f {
    let density = peak(ink);
    let optical = density * exposure;
    let level = 1.0 - exp(-2.1 * optical) + 0.11 * (1.0 - exp(-16.0 * optical));
    let hue = ink / max(density, 0.0001);
    let pigment = level * hue;
    if shading == 0.0 { return pigment; }

    let texel = vec2f(1.0) / vec2f(textureDimensions(a));
    let dx = vec2f(texel.x, 0.0);
    let dy = vec2f(0.0, texel.y);
    let sx = length(sampleAt(a, uv - dx).rgb) - length(sampleAt(a, uv + dx).rgb);
    let sy = length(sampleAt(a, uv - dy).rgb) - length(sampleAt(a, uv + dy).rgb);
    let normal = normalize(vec3f(vec2f(sx, sy) * 6.0, 0.16 + density));
    let tilt = dot(normal.xy, vec2f(-0.6, -0.8));
    let ridge = 1.0 - normal.z;
    let diffuse = 1.0 + 0.17 * tilt - 0.27 * ridge;
    let sheen = pow(saturate(0.8 * tilt + 0.6 * normal.z), 12.0);
    let glint = (vec3f(0.24) + hue * 0.22) * sheen * ridge * level;
    return mix(pigment, pigment * diffuse + glint, shading);
}

fn drawWall(uv: vec2f, color: vec3f) -> vec3f {
    if textureDimensions(b).x == 1u { return color; }
    let amount = sampleAt(b, uv).r;
    let edge = 1.0 - smoothstep(0.52, 0.82, amount);
    let slate = mix(vec3f(0.105, 0.162, 0.205), vec3f(0.52, 0.76, 0.82), edge);
    return mix(color, slate, smoothstep(0.35, 0.58, amount));
}

@fragment
fn display(@location(0) uv: vec2f) -> @location(0) vec4f {
    let ink = sampleAt(a, uv).rgb;
    let bloom = sampleAt(c, uv).rgb;
    let rays = sampleAt(d, uv) * params[0].z;
    let pigment = litInk(uv, ink, params[0].x, params[0].w);
    let haze = sqrt(max(bloom, vec3f(0.0))) * params[0].y;
    let glow = haze * (1.24 - 0.3 * rays.a) + rays.rgb * 0.18;
    let highlight = 0.44 * smoothstep(0.9, 3.6, peak(ink)) + 0.17 * peak(haze);
    let background = vec3f(0.004, 0.006, 0.014);
    let color = background + pigment + (glow + vec3f(highlight)) * (vec3f(1.0) - 0.5 * saturate(pigment));
    let pixel = floor(uv * vec2f(textureDimensions(a)));
    let noise = fract(52.982 * fract(dot(pixel, vec2f(0.06711, 0.00584)))) - 0.5;
    return vec4f(saturate(drawWall(uv, color) + vec3f(noise / 255.0)), 1.0);
}

@fragment
fn copy(@location(0) uv: vec2f) -> @location(0) vec4f {
    return vec4f(sampleAt(a, uv).rgb, 1.0);
}

@fragment
fn error(@location(0) uv: vec2f) -> @location(0) vec4f {
    let gain = select(1.0, params[0].x, params[0].x > 0.0);
    return vec4f(vec3f(abs(sampleAt(a, uv).r) * gain), 1.0);
}
