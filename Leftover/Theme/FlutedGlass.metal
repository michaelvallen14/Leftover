#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Makes the background look like it sits behind ribbed (fluted) glass:
/// the screen is cut into vertical ribs, and each rib bends, shifts and
/// stretches what's behind it, so the soft splash breaks into streaks.
///
/// - ribWidth: width of one rib, in points.
/// - strength: how much each rib bends the image (0 = flat glass).
/// - shading: how bright the lit edge of each rib is (kept small for text contrast).
/// - time: seconds, slowly slides the ribs' offsets (0 = still).
/// - size: the layer's size, so samples never fall off the edge.
[[ stitchable ]] half4 flutedGlass(
    float2 position,
    SwiftUI::Layer layer,
    float ribWidth,
    float strength,
    float shading,
    float time,
    float2 size
) {
    float rib = floor(position.x / ribWidth);
    float across = fract(position.x / ribWidth);   // 0 to 1 across one rib
    float centred = across * 2.0 - 1.0;            // -1 to 1

    // A rib is a thin cylinder lens: the further from its centre, the more
    // it bends. A negative bend mirrors the image inside each rib.
    float bend = -centred * strength * ribWidth;

    // Neighbouring ribs catch the image at different heights, which gives
    // the "fractured" look.
    float shift = sin(rib * 1.73 + time * 0.15) * ribWidth * 0.9;

    float2 base = float2(position.x + bend, position.y + shift);

    // Average a few samples down the rib: vertical streaks, like light
    // running down the grooves.
    half4 color = half4(0.0);
    for (int i = -2; i <= 2; i++) {
        float2 point = base + float2(0.0, float(i) * ribWidth * 0.5);
        color += layer.sample(clamp(point, float2(0.5), size - 0.5));
    }
    color /= 5.0;

    // A thin highlight on one edge of each rib and a soft shade on the other,
    // only where the glass actually bends some colour. Over a flat area there
    // is nothing to refract, so the ribs disappear, as with real glass.
    half3 behind = layer.sample(position).rgb;
    float refracted = saturate(float(length(color.rgb - behind)) * 10.0);
    float light = smoothstep(0.78, 1.0, across) - 0.6 * smoothstep(0.22, 0.0, across);
    color.rgb += half(light * shading * refracted) * color.a;
    return color;
}
