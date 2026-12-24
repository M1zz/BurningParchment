// NightSheet.metal
// 이어 붙인 밤 — 한 달 치 조각을 한 장의 양피지로 그린다.
// 칸을 잡음으로 비틀어 찢긴 이음새를 만들고, 넘겨 탄 밤은 가장자리가 그을린 구멍으로 남긴다.

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

namespace nightsheet {

// NightSheet.Cell 의 rawValue 와 같다
constant int kBlank = 1, kLate = 2, kKept = 3, kTonight = 4, kSmoked = 5;

static float hash(float2 p) {
    p = fract(p * float2(443.8975f, 397.2973f));
    p += dot(p, p.yx + 19.19f);
    return fract(p.x * p.y);
}

static float vnoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    float2 u = f * f * (3.0f - 2.0f * f);
    return mix(mix(hash(i), hash(i + float2(1, 0)), u.x),
               mix(hash(i + float2(0, 1)), hash(i + float2(1, 1)), u.x), u.y);
}

/// 평균 0, 대략 -1...1
static float fbm(float2 p, int octaves) {
    float v = 0.0f, a = 0.5f;
    for (int i = 0; i < octaves; i++) {
        v += a * (vnoise(p) * 2.0f - 1.0f);
        p = float2(p.x * 1.6f + p.y * 1.2f, -p.x * 1.2f + p.y * 1.6f) + 17.3f;
        a *= 0.5f;
    }
    return v;
}

struct Sheet {
    float2 grid;
    device const float *cells;
    int count;
    int only;

    int at(int2 c) const {
        if (c.x < 0 || c.y < 0 || c.x >= int(grid.x) || c.y >= int(grid.y)) return 0;
        int i = c.y * int(grid.x) + c.x;
        if (i >= count) return 0;
        int s = int(cells[i]);
        // 조각 하나만 그릴 때도 옆의 탄 자리는 남겨 그을음이 같게
        if (only >= 0) return i == only || s == kLate ? s : 0;
        return s;
    }
    bool paper(int2 c) const { int s = at(c); return s == kKept || s == kSmoked; }
};

/// 칸 좌표를 찢긴 결로 비튼다
static float2 warp(float2 p, float seed) {
    float2 s = float2(seed, seed * 1.7f);
    float2 slow = float2(fbm(p * 1.3f + s, 2), fbm(p * 1.3f + s + 41.0f, 2)) * 0.24f;
    float2 fine = float2(fbm(p * 7.0f + s + 9.0f, 4), fbm(p * 7.0f + s + 71.0f, 4)) * 0.055f;
    return p + slow + fine;
}

static float box(float2 q, int2 c, float round) {
    float2 d = abs(q - (float2(c) + 0.5f)) - 0.5f + round;
    return length(max(d, 0.0f)) + min(max(d.x, d.y), 0.0f) - round;
}

/// x: 종이가 없는 가장 가까운 자리까지, y: 타 버린 가장 가까운 자리까지 (칸 단위, 종이 안쪽이 +)
static float2 distances(thread const Sheet &sheet, float2 q) {
    int2 c = int2(floor(q));
    float bare = 1.0f, burnt = 1.0f;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            int2 n = c + int2(x, y);
            if (sheet.paper(n)) continue;
            if (sheet.at(n) == kLate) {
                float d = box(q, n, 0.34f);
                float h = clamp(0.5f + 0.5f * (burnt - d) / 0.16f, 0.0f, 1.0f);
                burnt = mix(burnt, d, h) - 0.16f * h * (1.0f - h);
            } else {
                bare = min(bare, box(q, n, 0.0f));
            }
        }
    }
    return float2(bare, burnt);
}

/// 종이의 가장자리까지 거리. 0 보다 작으면 종이가 없다.
static float cover(thread const Sheet &sheet, float2 q, float2 p, thread float2 &d) {
    d = distances(sheet, q);
    // 불길은 고르게 먹어 들어가지 않는다
    d.y += fbm(p * 4.2f + 5.0f, 4) * 0.13f - 0.015f;
    d.x += fbm(p * 22.0f, 2) * 0.016f - 0.012f;
    // 구석을 둥글린 탓에 칸 안에 남는 자투리는 종이가 아니다
    if (!sheet.paper(int2(floor(q)))) {
        bool hole = sheet.at(int2(floor(q))) == kLate;
        if (!hole || d.y < 0.05f) return -0.02f - max(0.0f, min(-d.x, -d.y));
        bool touches = false;
        for (int i = 0; i < 4; i++) {
            int2 o = i == 0 ? int2(1, 0) : i == 1 ? int2(-1, 0) : i == 2 ? int2(0, 1) : int2(0, -1);
            touches = touches || sheet.paper(int2(floor(q + float2(o) * 0.22f)));
        }
        if (!touches) return -0.02f;
    }
    return min(d.x, d.y);
}

} // namespace nightsheet

using namespace nightsheet;

[[stitchable]] half4 nightSheet(float2 pos, half4 color,
                                float2 size, float2 grid, float margin, float seed,
                                device const float *cells, int count,
                                half4 paperLight, half4 paperDark, half4 ink, half4 ember,
                                float only, float picked, float heat, float shade) {
    float2 cellSize = (size - margin * 2.0f) / grid;
    float2 p = (pos - margin) / cellSize;
    float2 q = warp(p, seed);
    Sheet sheet = { grid, cells, count, int(only) };
    int2 c = int2(floor(q));
    int index = c.y * int(grid.x) + c.x;
    int state = sheet.at(c);

    float2 d;
    float edge = cover(sheet, q, p, d);
    float px = 1.0f / cellSize.x;               // 1pt 를 칸 단위로
    float2 f = fract(q);
    float border = min(min(f.x, 1.0f - f.x), min(f.y, 1.0f - f.y));

    // ── 종이 밑: 그림자, 비어 있는 밤의 자리, 오늘 밤의 자리
    float3 under = float3(0.0f);
    float underA = 0.0f;
    {
        // 고르게 번지는 그림자: 나선으로 흩어 재고, 픽셀마다 돌려 층이 지지 않게 한다
        float soft = 0.0f;
        float spin = hash(pos * 0.37f) * 6.2831f;
        for (int i = 0; i < 14; i++) {
            float a = float(i) * 2.399963f + spin;
            float2 pt = p - (float2(1.2f, 4.5f) + float2(cos(a), sin(a)) * sqrt((float(i) + 0.5f) / 14.0f) * 7.0f) * px;
            float2 dt;
            soft += cover(sheet, warp(pt, seed), pt, dt) > 0.0f ? 1.0f : 0.0f;
        }
        underA = soft / 14.0f * shade;

        if (state == kBlank) {
            float line = 1.0f - smoothstep(0.4f * px, 1.3f * px, border);
            float a = line * 0.16f;
            under = mix(under * underA, float3(ink.rgb), a) ;
            underA = max(underA, a);
        } else if (state == kTonight) {
            // 불씨가 남아 있는 자리
            float glow = exp(-border * 9.0f) * (0.42f + 0.25f * fbm(p * 6.0f, 3)) + 0.07f;
            float line = 1.0f - smoothstep(0.5f * px, 1.8f * px, border);
            float a = clamp(max(glow, line * 0.85f), 0.0f, 1.0f);
            under = mix(under, float3(ember.rgb), a / max(a + underA * (1.0f - a), 0.001f));
            underA = a + underA * (1.0f - a);
        }
    }

    // ── 종이
    float2 g = p / grid;
    float along = clamp((g.x + g.y) * 0.5f, 0.0f, 1.0f);
    float3 paper = mix(float3(paperLight.rgb), float3(paperDark.rgb), along * 0.75f + 0.08f);

    // 조각마다 빛바랜 정도가 조금씩 다르다
    float tone = hash(float2(c) + seed * 0.13f) - 0.5f;
    paper *= 1.0f + tone * 0.09f;
    paper = mix(paper, paper * float3(1.04f, 0.98f, 0.90f), hash(float2(c) + 7.0f) * 0.8f);

    // 얼룩 · 결 · 섬유
    float turn = hash(float2(c) + 3.0f) * 6.2831f;
    float2 r = float2(cos(turn) * pos.x - sin(turn) * pos.y, sin(turn) * pos.x + cos(turn) * pos.y);
    float stain = fbm(p * 1.1f + seed, 5);
    float grain = fbm(pos * 0.55f, 3);
    float fibre = fbm(float2(r.x * 0.16f, r.y * 0.55f) + stain * 2.5f, 3);
    float vein = 1.0f - smoothstep(0.0f, 0.05f, abs(fbm(p * 2.3f + 30.0f, 4)));
    paper *= 1.0f + stain * 0.20f + grain * 0.07f + fibre * 0.035f;
    paper *= 1.0f - vein * 0.05f;
    float fox = smoothstep(0.42f, 0.62f, fbm(p * 5.0f + 90.0f, 3));
    paper *= mix(float3(1.0f), float3(0.86f, 0.74f, 0.58f), fox * 0.55f);

    if (state == kSmoked) {
        float smoke = 0.15f + 0.10f * fbm(p * 2.4f + 13.0f, 4);
        paper *= mix(float3(1.0f), float3(0.52f, 0.46f, 0.42f), smoke);
    }

    // 이음새 — 아래 · 오른쪽 조각이 위에 겹쳐 얹힌다
    {
        bool l = sheet.paper(c + int2(-1, 0)), rgt = sheet.paper(c + int2(1, 0));
        bool t = sheet.paper(c + int2(0, -1)), b = sheet.paper(c + int2(0, 1));
        float dr = rgt ? 1.0f - f.x : 1.0f, db = b ? 1.0f - f.y : 1.0f;
        float dl = l ? f.x : 1.0f, dt = t ? f.y : 1.0f;
        float below = min(dr, db), above = min(dl, dt);
        float drop = exp(-below / (3.2f * px)) * 0.40f + exp(-below / (0.8f * px)) * 0.28f;
        paper *= 1.0f - drop * float3(0.75f, 0.90f, 1.0f);
        // 찢긴 단면은 속살이라 밝다
        float width = (1.5f + 0.9f * fbm(p * 9.0f, 2)) * px;
        float lip = 1.0f - smoothstep(width * 0.5f, width, above);
        paper = mix(paper, min(paper * 1.22f + 0.05f, 1.0f), lip * 0.8f);
    }

    // 그냥 찢긴 바깥 가장자리
    {
        float width = (2.0f + 1.2f * fbm(p * 8.0f + 3.0f, 2)) * px;
        float lip = 1.0f - smoothstep(width * 0.4f, width, d.x);
        paper = mix(paper, min(paper * 1.18f + 0.05f, 1.0f), lip * 0.75f);
        paper *= 1.0f - 0.10f * exp(-max(d.x - width, 0.0f) / (4.0f * px));
    }

    // 그을음 — 멀리서부터 누렇게, 갈색, 숯
    {
        float b = max(d.y, 0.0f) / px;          // pt
        float lick = 1.0f + 0.45f * fbm(p * 3.1f + 60.0f, 4);
        float toast = exp(-b / (11.0f * lick));
        float brown = exp(-pow(b / (6.2f * lick), 1.5f));
        float coal = 1.0f - smoothstep(1.2f, 4.2f * lick, b);
        paper = mix(paper, paper * float3(0.80f, 0.60f, 0.38f), toast * 0.85f);
        paper = mix(paper, float3(0.27f, 0.135f, 0.055f) * (1.0f + grain * 0.35f), brown * 0.88f);
        paper = mix(paper, float3(0.075f, 0.048f, 0.035f) * (1.0f + grain * 0.9f), coal);
        // 숯 끝에 앉은 재
        float ash = (1.0f - smoothstep(0.3f, 1.3f, b)) * smoothstep(0.0f, 0.35f, fbm(p * 16.0f, 3) + 0.1f);
        paper = mix(paper, float3(0.50f, 0.45f, 0.40f), ash * 0.55f);
    }

    // 막 붙은 조각은 이음새가 아직 뜨겁다 / 고른 조각은 테두리가 밝다
    if (index == int(picked)) {
        float line = 1.0f - smoothstep(1.8f * px, 3.0f * px, border);
        paper = mix(paper, float3(ember.rgb), line * 0.95f);
        paper = mix(paper, paper * 1.10f, 0.6f);
    }
    if (heat > 0.0f && index == int(only)) {
        float hot = min(border, max(edge, 0.0f)) / px;
        paper = mix(paper, float3(1.0f, 0.50f, 0.10f), exp(-hot / 5.0f) * heat);
        paper = mix(paper, float3(1.0f, 0.88f, 0.55f), exp(-hot / 1.5f) * heat);
    }

    float a = smoothstep(0.0f, 0.9f * px, edge);
    if (only >= 0.0f && index != int(only)) a = 0.0f;
    float3 rgb = mix(under * underA, clamp(paper, 0.0f, 1.0f), a);
    float alpha = a + underA * (1.0f - a);
    return half4(half3(rgb), half(alpha));
}
