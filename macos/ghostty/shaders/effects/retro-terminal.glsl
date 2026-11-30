// Original shader collected from: https://www.shadertoy.com/view/WsVSzV
// Licensed under Shadertoy's default since the original creator didn't provide any license. (CC BY NC SA 3.0)
// Slight modifications were made to give a green-ish effect.

float warp = 0.25; // simulate curvature of CRT monitor
float scan = 0.50; // simulate darkness between scanlines

void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    // squared distance from center
    vec2 uv = fragCoord / iResolution.xy;
    vec2 dc = abs(0.5 - uv);
    dc *= dc;
    
    // warp the fragment coordinates
    uv.x -= 0.5; uv.x *= 1.0 + (dc.y * (0.3 * warp)); uv.x += 0.5;
    uv.y -= 0.5; uv.y *= 1.0 + (dc.x * (0.4 * warp)); uv.y += 0.5;

    // ЗАМЕНА: прижимаем координаты к границам вместо отрисовки черного
    uv = clamp(uv, 0.0, 1.0);

    // determine if we are drawing in a scanline
    float apply = abs(sin(fragCoord.y) * 0.5 * scan);
    
    // sample the texture and apply a teal tint
    vec3 color = texture(iChannel0, uv).rgb;
    vec3 tealTint = vec3(1.0, 1.0, 1.0); // Оставил белым, как вы просили ранее

    // mix the sampled color with the teal tint based on scanline intensity
    fragColor = vec4(mix(color * tealTint, vec3(0.0), apply), 1.0);
}
